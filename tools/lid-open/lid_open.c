/*
 * tapeos_lid_open: keep a virtual "Lid Switch" (SW_LID = 0, open) uinput device
 * alive on desktop PCs that have no ACPI lid switch.
 *
 * Google's desktop-services.jar (DesktopAudioVolumeService) queries InputManager
 * for SW_LID at boot and treats a missing lid switch as closed, sending
 * master-mute=true to dras (silencing wired, USB, and Bluetooth A2DP audio).
 */
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

int main(void) {
    int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
    if (fd < 0)
        return 1;

    if (ioctl(fd, UI_SET_EVBIT, EV_SW) < 0 ||
        ioctl(fd, UI_SET_SWBIT, SW_LID) < 0) {
        close(fd);
        return 1;
    }

    struct uinput_setup usetup;
    memset(&usetup, 0, sizeof(usetup));
    usetup.id.bustype = BUS_HOST;
    usetup.id.vendor = 0x0000;
    usetup.id.product = 0x0005;
    usetup.id.version = 1;
    strncpy(usetup.name, "Lid Switch", UINPUT_MAX_NAME_SIZE - 1);

    if (ioctl(fd, UI_DEV_SETUP, &usetup) < 0 ||
        ioctl(fd, UI_DEV_CREATE) < 0) {
        close(fd);
        return 1;
    }

    struct input_event ev[2];
    memset(ev, 0, sizeof(ev));
    ev[0].type = EV_SW;
    ev[0].code = SW_LID;
    ev[0].value = 0; /* 0 = lid open */
    ev[1].type = EV_SYN;
    ev[1].code = SYN_REPORT;
    ev[1].value = 0;
    (void)write(fd, ev, sizeof(ev));

    for (;;)
        pause();
}
