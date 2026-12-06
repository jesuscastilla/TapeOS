/*
 * tapeos_patch_diag: deterministic in-place DEX bytecode patcher for preinstalled
 * uncompressed-DEX system APKs (DiagnosticsPrebuilt.apk & SystemUITitan.apk).
 *
 * Preserves exact file size, ZIP entry offsets, and APK Signature Scheme v2/v3
 * block structure (required by PackageManager's system-partition scanner), while
 * updating:
 *   1. Target Dalvik instruction bytes in classes*.dex
 *   2. DEX header SHA-1 signature (dex[12..31] over dex[32..end])
 *   3. DEX header Adler-32 checksum (dex[8..11] over dex[12..end])
 *   4. ZIP Local File Header & Central Directory CRC-32 for the modified DEX.
 *
 * Modes:
 *   tapeos_patch_diag --diagnostics <src.apk> <dst.apk>
 *       Replaces `invoke-static {..}, *BatteryCardKt;->BatteryCard(..)` right
 *       before `CpuCard` in OverviewPage with 3x `nop` (6 zero bytes).
 *
 *   tapeos_patch_diag --hide-titan-brightness <src.apk> <dst.apk>
 *       Flips `QuickSettingsContainerViewModel` displayType==1 branch (`01 46` ->
 *       `01 76`) so SystemUITitan hides the dead brightness slider on desktop PCs
 *       whose monitor lacks DDC/CI and backlight sysfs.
 */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static inline uint32_t rol32(uint32_t v, int s) { return (v << s) | (v >> (32 - s)); }

static void sha1_block(uint32_t st[5], const uint8_t b[64]) {
    uint32_t w[80];
    for (int i = 0; i < 16; ++i)
        w[i] = ((uint32_t)b[i * 4] << 24) | ((uint32_t)b[i * 4 + 1] << 16) |
               ((uint32_t)b[i * 4 + 2] << 8) | (uint32_t)b[i * 4 + 3];
    for (int i = 16; i < 80; ++i)
        w[i] = rol32(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);

    uint32_t a = st[0], b0 = st[1], c = st[2], d = st[3], e = st[4];
    for (int i = 0; i < 80; ++i) {
        uint32_t f, k;
        if (i < 20)      { f = (b0 & c) | ((~b0) & d); k = 0x5A827999u; }
        else if (i < 40) { f = b0 ^ c ^ d;             k = 0x6ED9EBA1u; }
        else if (i < 60) { f = (b0 & c) | (b0 & d) | (c & d); k = 0x8F1BBCDCu; }
        else             { f = b0 ^ c ^ d;             k = 0xCA62C1D6u; }
        uint32_t t = rol32(a, 5) + f + e + k + w[i];
        e = d; d = c; c = rol32(b0, 30); b0 = a; a = t;
    }
    st[0] += a; st[1] += b0; st[2] += c; st[3] += d; st[4] += e;
}

static void sha1_compute(const uint8_t *data, size_t len, uint8_t out[20]) {
    uint32_t st[5] = { 0x67452301u, 0xEFCDAB89u, 0x98BADCFEu, 0x10325476u, 0xC3D2E1F0u };
    size_t off = 0;
    while (off + 64 <= len) {
        sha1_block(st, data + off);
        off += 64;
    }
    uint8_t tail[128] = {0};
    size_t rem = len - off;
    if (rem) memcpy(tail, data + off, rem);
    tail[rem] = 0x80;
    size_t blocks = (rem >= 56) ? 2 : 1;
    uint64_t bits = (uint64_t)len * 8u;
    for (int i = 0; i < 8; ++i)
        tail[blocks * 64 - 1 - i] = (uint8_t)(bits >> (i * 8));
    sha1_block(st, tail);
    if (blocks == 2) sha1_block(st, tail + 64);
    for (int i = 0; i < 5; ++i) {
        out[i * 4 + 0] = (uint8_t)(st[i] >> 24);
        out[i * 4 + 1] = (uint8_t)(st[i] >> 16);
        out[i * 4 + 2] = (uint8_t)(st[i] >> 8);
        out[i * 4 + 3] = (uint8_t)(st[i]);
    }
}

static uint32_t adler32_compute(const uint8_t *data, size_t len) {
    const uint32_t MOD = 65521u;
    uint32_t a = 1, b = 0;
    size_t i = 0;
    while (i < len) {
        size_t chunk = len - i;
        if (chunk > 5552) chunk = 5552;
        for (size_t j = 0; j < chunk; ++j) {
            a += data[i + j];
            b += a;
        }
        a %= MOD;
        b %= MOD;
        i += chunk;
    }
    return (b << 16) | a;
}

static uint32_t crc32_compute(const uint8_t *data, size_t len) {
    static uint32_t tab[256];
    static int init = 0;
    if (!init) {
        for (uint32_t i = 0; i < 256; ++i) {
            uint32_t c = i;
            for (int k = 0; k < 8; ++k)
                c = (c & 1) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
            tab[i] = c;
        }
        init = 1;
    }
    uint32_t crc = 0xFFFFFFFFu;
    for (size_t i = 0; i < len; ++i)
        crc = tab[(crc ^ data[i]) & 0xFFu] ^ (crc >> 8);
    return crc ^ 0xFFFFFFFFu;
}

static inline uint16_t r16(const uint8_t *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static inline uint32_t r32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static inline void w32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); p[2] = (uint8_t)(v >> 16); p[3] = (uint8_t)(v >> 24);
}

static const char *dex_get_string(const uint8_t *dex, size_t dex_len, uint32_t str_idx, size_t *slen_out) {
    uint32_t str_cnt = r32(dex + 0x38);
    uint32_t str_off = r32(dex + 0x3C);
    if (str_idx >= str_cnt || (size_t)str_off + (size_t)str_idx * 4 + 4 > dex_len) return NULL;
    uint32_t data_off = r32(dex + str_off + str_idx * 4);
    if (data_off >= dex_len) return NULL;
    size_t p = data_off;
    while (p < dex_len && (dex[p] & 0x80)) ++p;
    ++p;
    if (p >= dex_len) return NULL;
    const char *s = (const char *)(dex + p);
    size_t max_rem = dex_len - p;
    size_t l = strnlen(s, max_rem);
    if (l == max_rem) return NULL;
    if (slen_out) *slen_out = l;
    return s;
}

static int str_ends_with(const char *s, size_t slen, const char *suf) {
    size_t suflen = strlen(suf);
    return (slen >= suflen && memcmp(s + slen - suflen, suf, suflen) == 0);
}

static int dex_find_method(
    const uint8_t *dex, size_t dex_len,
    const char *class_suffix,
    const char *method_name,
    uint16_t *matches_out, int max_matches
) {
    if (dex_len < 0x70 || memcmp(dex, "dex\n", 4) != 0) return 0;
    uint32_t type_cnt = r32(dex + 0x40), type_off = r32(dex + 0x44);
    uint32_t meth_cnt = r32(dex + 0x58), meth_off = r32(dex + 0x5C);
    if ((size_t)type_off + (size_t)type_cnt * 4 > dex_len) return 0;
    if ((size_t)meth_off + (size_t)meth_cnt * 8 > dex_len) return 0;

    int found = 0;
    size_t mname_len = strlen(method_name);
    for (uint32_t i = 0; i < meth_cnt && i <= 0xFFFFu && found < max_matches; ++i) {
        const uint8_t *m = dex + meth_off + i * 8;
        uint16_t cls_idx = r16(m);
        uint32_t name_idx = r32(m + 4);
        size_t nlen = 0;
        const char *nstr = dex_get_string(dex, dex_len, name_idx, &nlen);
        if (!nstr || nlen != mname_len || memcmp(nstr, method_name, mname_len) != 0)
            continue;
        if (class_suffix) {
            if (cls_idx >= type_cnt) continue;
            uint32_t desc_idx = r32(dex + type_off + cls_idx * 4);
            size_t clen = 0;
            const char *cstr = dex_get_string(dex, dex_len, desc_idx, &clen);
            if (!cstr || !str_ends_with(cstr, clen, class_suffix))
                continue;
        }
        matches_out[found++] = (uint16_t)i;
    }
    return found;
}

static int patch_dex_diagnostics(uint8_t *dex, size_t dex_len) {
    uint16_t m_batt[8], m_cpu[8];
    int nb = dex_find_method(dex, dex_len, "BatteryCardKt;", "BatteryCard", m_batt, 8);
    int nc = dex_find_method(dex, dex_len, "CpuCardKt;", "CpuCard", m_cpu, 8);
    if (nb <= 0 || nc <= 0) return 0;

    for (size_t off = 0x70; off + 18 <= dex_len; off += 2) {
        if ((dex[off] != 0x71 && dex[off] != 0x77) || (dex[off + 6] != 0x71 && dex[off + 6] != 0x77))
            continue;
        uint16_t c1 = r16(dex + off + 2);
        uint16_t c2 = r16(dex + off + 8);
        int ok1 = 0, ok2 = 0;
        for (int i = 0; i < nb; ++i) if (c1 == m_batt[i]) ok1 = 1;
        for (int i = 0; i < nc; ++i) if (c2 == m_cpu[i])  ok2 = 1;
        if (ok1 && ok2) {
            memset(dex + off, 0, 6);
            return 1;
        }
    }
    return 0;
}

static uint32_t read_uleb128(const uint8_t *dex, size_t dex_len, size_t *pos) {
    uint32_t res = 0;
    int shift = 0;
    while (*pos < dex_len && shift < 35) {
        uint8_t b = dex[(*pos)++];
        res |= (uint32_t)(b & 0x7Fu) << shift;
        if (!(b & 0x80u)) break;
        shift += 7;
    }
    return res;
}

static int patch_dex_titan_brightness(uint8_t *dex, size_t dex_len) {
    if (dex_len < 0x70 || memcmp(dex, "dex\n", 4) != 0) return 0;
    uint32_t type_cnt = r32(dex + 0x40), type_off = r32(dex + 0x44);
    uint32_t cls_cnt  = r32(dex + 0x60), cls_off  = r32(dex + 0x64);
    if ((size_t)type_off + (size_t)type_cnt * 4 > dex_len) return 0;
    if ((size_t)cls_off + (size_t)cls_cnt * 32 > dex_len) return 0;

    static const uint8_t seq[14] = {
        0x0a, 0x06, 0x12, 0x07, 0x33, 0x46, 0x04, 0x00,
        0x01, 0x46, 0x28, 0x02, 0x01, 0x76
    };

    for (uint32_t i = 0; i < cls_cnt; ++i) {
        const uint8_t *cd = dex + cls_off + (size_t)i * 32;
        uint32_t cidx = r32(cd);
        uint32_t cdo  = r32(cd + 24);
        if (!cdo || cdo >= dex_len || cidx >= type_cnt) continue;

        uint32_t desc_idx = r32(dex + type_off + (size_t)cidx * 4);
        size_t clen = 0;
        const char *cname = dex_get_string(dex, dex_len, desc_idx, &clen);
        if (!cname || !memmem(cname, clen, "QuickSettingsContainerViewModel$", 32))
            continue;

        size_t p = cdo;
        uint32_t sf = read_uleb128(dex, dex_len, &p);
        uint32_t inf = read_uleb128(dex, dex_len, &p);
        uint32_t dm = read_uleb128(dex, dex_len, &p);
        uint32_t vm = read_uleb128(dex, dex_len, &p);
        for (uint32_t k = 0; k < sf + inf && p < dex_len; ++k) {
            (void)read_uleb128(dex, dex_len, &p);
            (void)read_uleb128(dex, dex_len, &p);
        }
        for (uint32_t m = 0; m < dm + vm && p < dex_len; ++m) {
            (void)read_uleb128(dex, dex_len, &p);
            (void)read_uleb128(dex, dex_len, &p);
            uint32_t coff = read_uleb128(dex, dex_len, &p);
            if (!coff || (size_t)coff + 16 > dex_len) continue;
            uint32_t ins_sz = r32(dex + coff + 12);
            size_t code_start = (size_t)coff + 16;
            size_t code_bytes = (size_t)ins_sz * 2;
            if (code_start + code_bytes > dex_len) continue;
            uint8_t *hit = memmem(dex + code_start, code_bytes, seq, sizeof(seq));
            if (hit && ((size_t)(hit - (dex + code_start)) % 2 == 0)) {
                hit[9] = 0x76; /* 01 46 (move v6,v4=true) -> 01 76 (move v6,v7=false) */
                return 1;
            }
        }
    }
    return 0;
}

static void refresh_dex_hashes(uint8_t *dex, size_t dex_len) {
    sha1_compute(dex + 32, dex_len - 32, dex + 12);
    uint32_t adl = adler32_compute(dex + 12, dex_len - 12);
    w32(dex + 8, adl);
}

int main(int argc, char **argv) {
    if (argc != 4) {
        fprintf(stderr, "Usage: %s <--diagnostics|--hide-titan-brightness> <src.apk> <dst.apk>\n", argv[0]);
        return 2;
    }
    int mode_diag = (strcmp(argv[1], "--diagnostics") == 0);
    int mode_titan = (strcmp(argv[1], "--hide-titan-brightness") == 0);
    if (!mode_diag && !mode_titan) return 2;

    int fd = open(argv[2], O_RDONLY);
    if (fd < 0) { perror("open src"); return 1; }
    struct stat st;
    if (fstat(fd, &st) < 0 || st.st_size < 64) { close(fd); return 1; }
    size_t apk_len = (size_t)st.st_size;
    uint8_t *apk = malloc(apk_len);
    if (!apk) { close(fd); return 1; }
    size_t got = 0;
    while (got < apk_len) {
        ssize_t r = read(fd, apk + got, apk_len - got);
        if (r <= 0) break;
        got += (size_t)r;
    }
    close(fd);
    if (got != apk_len) { free(apk); return 1; }

    ssize_t eocd = -1;
    for (ssize_t p = (ssize_t)apk_len - 22; p >= 0 && p >= (ssize_t)apk_len - 65558; --p) {
        if (r32(apk + p) == 0x06054b50u) { eocd = p; break; }
    }
    if (eocd < 0) { fprintf(stderr, "Not a valid APK/ZIP\n"); free(apk); return 1; }

    uint16_t cd_cnt = r16(apk + eocd + 10);
    uint32_t cd_off = r32(apk + eocd + 16);
    if (cd_off >= apk_len) { free(apk); return 1; }

    int patched_any = 0;
    size_t p = cd_off;
    for (uint16_t idx = 0; idx < cd_cnt && p + 46 <= (size_t)eocd; ++idx) {
        if (r32(apk + p) != 0x02014b50u) break;
        uint16_t method = r16(apk + p + 10);
        uint32_t comp_sz = r32(apk + p + 20);
        uint32_t uncomp_sz = r32(apk + p + 24);
        uint16_t fn_len = r16(apk + p + 28);
        uint16_t ex_len = r16(apk + p + 30);
        uint16_t cm_len = r16(apk + p + 32);
        uint32_t lfh_off = r32(apk + p + 42);
        if (p + 46 + fn_len > apk_len) break;

        const char *fname = (const char *)(apk + p + 46);
        int is_dex = (fn_len >= 11 && memcmp(fname, "classes", 7) == 0 && memcmp(fname + fn_len - 4, ".dex", 4) == 0);
        if (is_dex && method == 0 && comp_sz == uncomp_sz && (size_t)lfh_off + 30 <= apk_len && r32(apk + lfh_off) == 0x04034b50u) {
            uint16_t l_fn = r16(apk + lfh_off + 26);
            uint16_t l_ex = r16(apk + lfh_off + 28);
            size_t data_off = (size_t)lfh_off + 30 + l_fn + l_ex;
            if (data_off + comp_sz <= apk_len) {
                uint8_t *dex = apk + data_off;
                int hit = mode_diag ? patch_dex_diagnostics(dex, comp_sz)
                                    : patch_dex_titan_brightness(dex, comp_sz);
                if (hit) {
                    refresh_dex_hashes(dex, comp_sz);
                    uint32_t new_crc = crc32_compute(dex, comp_sz);
                    w32(apk + lfh_off + 14, new_crc);
                    w32(apk + p + 16, new_crc);
                    patched_any = 1;
                    break;
                }
            }
        }
        p += 46 + fn_len + ex_len + cm_len;
    }

    if (!patched_any) {
        fprintf(stderr, "Target DEX pattern not found in %s\n", argv[2]);
        free(apk);
        return 3;
    }

    char tmp_path[512];
    snprintf(tmp_path, sizeof(tmp_path), "%s.tmp", argv[3]);
    int out_fd = open(tmp_path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out_fd < 0) { perror("open dst"); free(apk); return 1; }
    size_t wr = 0;
    while (wr < apk_len) {
        ssize_t w = write(out_fd, apk + wr, apk_len - wr);
        if (w <= 0) { close(out_fd); unlink(tmp_path); free(apk); return 1; }
        wr += (size_t)w;
    }
    fsync(out_fd);
    close(out_fd);
    free(apk);
    if (rename(tmp_path, argv[3]) < 0) { perror("rename dst"); unlink(tmp_path); return 1; }
    return 0;
}
