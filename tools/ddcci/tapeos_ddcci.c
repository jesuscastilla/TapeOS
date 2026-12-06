/*
 * tapeos_ddcci: VESA DDC/CI monitor brightness probe & daemon for TapeOS.
 *
 * Modes:
 *   tapeos_ddcci --probe          Exit 0 if >=1 DRM/GPU I2C monitor supports VCP 0x10
 *                                 (Luminance), else exit 1. Never touches SMBus/SPD.
 *   tapeos_ddcci --set <0..100>   Set monitor hardware luminance to <pct>%.
 *   tapeos_ddcci --daemon         Watch Android screen_brightness (0..255) via
 *                                 inotify + `/system/bin/cmd settings` and drive
 *                                 VESA DDC/CI Set VCP 0x10 smoothly with rate limiting.
 */
#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/i2c-dev.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define DDCCI_ADDR 0x37
#define MAX_MONITORS 8

struct ddcci_mon {
    int bus_num;
    uint16_t max_val;
    uint16_t cur_val;
};

static volatile sig_atomic_t g_stop = 0;
static void on_sig(int s) { (void)s; g_stop = 1; }

static int str_icontains(const char *hay, const char *needle) {
    size_t nl = strlen(needle);
    if (!nl) return 1;
    for (; *hay; ++hay) {
        size_t i = 0;
        while (i < nl && hay[i] && tolower((unsigned char)hay[i]) == tolower((unsigned char)needle[i]))
            ++i;
        if (i == nl) return 1;
    }
    return 0;
}

static int is_safe_display_i2c_bus(int bus) {
    char p[128], name[128] = {0}, link[256] = {0};
    snprintf(p, sizeof(p), "/sys/class/i2c-dev/i2c-%d/name", bus);
    int fd = open(p, O_RDONLY);
    if (fd >= 0) {
        ssize_t n = read(fd, name, sizeof(name) - 1);
        if (n > 0) name[n] = '\0';
        close(fd);
    }
    snprintf(p, sizeof(p), "/sys/class/i2c-dev/i2c-%d/device", bus);
    ssize_t ln = readlink(p, link, sizeof(link) - 1);
    if (ln > 0) link[ln] = '\0';

    const char *deny[] = {
        "smbus", "piix4", "i801", "ismt", "nct", "spd", "pmbus", "designware", "synopsys", "elan", "hid", NULL
    };
    for (int i = 0; deny[i]; ++i) {
        if (str_icontains(name, deny[i])) return 0;
    }

    const char *allow[] = {
        "nvkm", "nouveau", "nvidia", "amdgpu", "radeon", "i915", "xe", "gmbus",
        "aux", "dp", "hdmi", "dvi", "vga", "drm", "card", "display", NULL
    };
    for (int i = 0; allow[i]; ++i) {
        if (str_icontains(name, allow[i]) || str_icontains(link, allow[i]))
            return 1;
    }
    return 0;
}

static int ddcci_get_vcp10(int bus, uint16_t *max_out, uint16_t *cur_out) {
    char dev[32];
    snprintf(dev, sizeof(dev), "/dev/i2c-%d", bus);
    int fd = open(dev, O_RDWR | O_CLOEXEC);
    if (fd < 0) return -1;
    if (ioctl(fd, I2C_SLAVE, DDCCI_ADDR) < 0) {
        close(fd);
        return -1;
    }

    uint8_t req[5] = { 0x51, 0x82, 0x01, 0x10, (uint8_t)((DDCCI_ADDR << 1) ^ 0x51 ^ 0x82 ^ 0x01 ^ 0x10) };
    for (int attempt = 0; attempt < 2; ++attempt) {
        if (write(fd, req, sizeof(req)) == (ssize_t)sizeof(req)) {
            usleep(48000);
            uint8_t rep[12] = {0};
            ssize_t r = read(fd, rep, sizeof(rep));
            if (r >= 10) {
                int off = -1;
                if (rep[0] == 0x6E && (rep[1] & 0xF0) == 0x80 && rep[2] == 0x02 && rep[3] == 0x00 && rep[4] == 0x10)
                    off = 6;
                else if ((rep[0] & 0xF0) == 0x80 && rep[1] == 0x02 && rep[2] == 0x00 && rep[3] == 0x10)
                    off = 5;
                if (off > 0 && off + 3 < r) {
                    uint16_t mv = (uint16_t)((rep[off] << 8) | rep[off + 1]);
                    uint16_t cv = (uint16_t)((rep[off + 2] << 8) | rep[off + 3]);
                    if (mv > 0) {
                        *max_out = mv;
                        *cur_out = cv;
                        close(fd);
                        return 0;
                    }
                }
            }
        }
        usleep(30000);
    }
    close(fd);
    return -1;
}

static int ddcci_set_vcp10(int bus, uint16_t val) {
    char dev[32];
    snprintf(dev, sizeof(dev), "/dev/i2c-%d", bus);
    int fd = open(dev, O_RDWR | O_CLOEXEC);
    if (fd < 0) return -1;
    if (ioctl(fd, I2C_SLAVE, DDCCI_ADDR) < 0) {
        close(fd);
        return -1;
    }
    uint8_t hi = (uint8_t)((val >> 8) & 0xFF);
    uint8_t lo = (uint8_t)(val & 0xFF);
    uint8_t chk = (uint8_t)((DDCCI_ADDR << 1) ^ 0x51 ^ 0x84 ^ 0x03 ^ 0x10 ^ hi ^ lo);
    uint8_t pkt[7] = { 0x51, 0x84, 0x03, 0x10, hi, lo, chk };
    ssize_t w = write(fd, pkt, sizeof(pkt));
    close(fd);
    usleep(55000);
    return (w == (ssize_t)sizeof(pkt)) ? 0 : -1;
}

static int discover_monitors(struct ddcci_mon *mons, int max_mons) {
    DIR *d = opendir("/dev");
    if (!d) return 0;
    int count = 0;
    struct dirent *de;
    while ((de = readdir(d)) != NULL && count < max_mons) {
        if (strncmp(de->d_name, "i2c-", 4) != 0) continue;
        int bus = atoi(de->d_name + 4);
        if (bus < 0 || !is_safe_display_i2c_bus(bus)) continue;
        uint16_t mv = 0, cv = 0;
        if (ddcci_get_vcp10(bus, &mv, &cv) == 0) {
            mons[count].bus_num = bus;
            mons[count].max_val = mv;
            mons[count].cur_val = cv;
            ++count;
        }
    }
    closedir(d);
    return count;
}

static int read_android_brightness_255(void) {
    FILE *fp = popen("/system/bin/cmd settings get system screen_brightness 2>/dev/null", "r");
    if (!fp) return -1;
    char buf[64] = {0};
    char *s = fgets(buf, sizeof(buf), fp);
    pclose(fp);
    if (!s) return -1;
    while (*s && isspace((unsigned char)*s)) ++s;
    if (!isdigit((unsigned char)*s)) return -1;
    int v = atoi(s);
    if (v < 0) v = 0;
    if (v > 255) v = 255;
    return v;
}

int main(int argc, char **argv) {
    struct ddcci_mon mons[MAX_MONITORS];
    if (argc >= 2 && strcmp(argv[1], "--probe") == 0) {
        int n = discover_monitors(mons, MAX_MONITORS);
        for (int i = 0; i < n; ++i) {
            printf("i2c-%d cur=%u max=%u\n", mons[i].bus_num, mons[i].cur_val, mons[i].max_val);
        }
        return (n > 0) ? 0 : 1;
    }

    if (argc >= 3 && strcmp(argv[1], "--set") == 0) {
        int pct = atoi(argv[2]);
        if (pct < 0) pct = 0;
        if (pct > 100) pct = 100;
        int n = discover_monitors(mons, MAX_MONITORS);
        if (n <= 0) return 1;
        for (int i = 0; i < n; ++i) {
            uint16_t target = (uint16_t)(((uint32_t)pct * mons[i].max_val + 50u) / 100u);
            ddcci_set_vcp10(mons[i].bus_num, target);
        }
        return 0;
    }

    signal(SIGTERM, on_sig);
    signal(SIGINT, on_sig);

    int n = discover_monitors(mons, MAX_MONITORS);
    if (n <= 0) return 1;

    int in_fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    if (in_fd >= 0) {
        inotify_add_watch(in_fd, "/data/system/users/0", IN_MODIFY | IN_CLOSE_WRITE | IN_MOVED_TO);
    }

    int last_b = -1;
    uint8_t evbuf[512];
    while (!g_stop) {
        if (in_fd >= 0) {
            struct pollfd pfd = { .fd = in_fd, .events = POLLIN };
            int pr = poll(&pfd, 1, 1500);
            if (pr > 0 && (pfd.revents & POLLIN)) {
                while (read(in_fd, evbuf, sizeof(evbuf)) > 0) {}
            }
        } else {
            usleep(1000000);
        }

        int b = read_android_brightness_255();
        if (b >= 0 && b != last_b) {
            last_b = b;
            for (int i = 0; i < n; ++i) {
                uint16_t target = (uint16_t)(((uint32_t)b * mons[i].max_val + 127u) / 255u);
                ddcci_set_vcp10(mons[i].bus_num, target);
            }
        }
    }

    if (in_fd >= 0) close(in_fd);
    return 0;
}
