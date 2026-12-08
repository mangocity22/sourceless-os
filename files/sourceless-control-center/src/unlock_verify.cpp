#include <array>
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <fstream>
#include <iostream>
#include <string>
#include <string_view>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <syslog.h>
#include <time.h>
#include <unistd.h>

#if __has_include("generated_master_seed.h")
#include "generated_master_seed.h"
#else
#define SL_HAS_MASTER_SEED 0
#endif

namespace {

constexpr const char *UNLOCK_KEY_PATH = "/etc/sourceless/certs/unlock.key";
constexpr const char *UNLOCK_USED_FLAG = "/etc/sourceless/certs/.unlock_used";
constexpr const char *TAMPER_FLAG = "/etc/sourceless/.tamper_detected";
constexpr const char *ENROLLED_HWID_PATH = "/etc/sourceless/enrolled_hwid";
constexpr const char *DMI_UUID_PATH = "/sys/class/dmi/id/product_uuid";
constexpr const char *MACHINE_ID_PATH = "/etc/machine-id";

constexpr uint32_t SHA256_IV[8] = {
    0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
    0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u,
};

constexpr uint32_t SHA256_K[64] = {
    0x428A2F98u, 0x71374491u, 0xB5C0FBCFu, 0xE9B5DBA5u, 0x3956C25Bu, 0x59F111F1u, 0x923F82A4u, 0xAB1C5ED5u,
    0xD807AA98u, 0x12835B01u, 0x243185BEu, 0x550C7DC3u, 0x72BE5D74u, 0x80DEB1FEu, 0x9BDC06A7u, 0xC19BF174u,
    0xE49B69C1u, 0xEFBE4786u, 0x0FC19DC6u, 0x240CA1CCu, 0x2DE92C6Fu, 0x4A7484AAu, 0x5CB0A9DCu, 0x76F988DAu,
    0x983E5152u, 0xA831C66Du, 0xB00327C8u, 0xBF597FC7u, 0xC6E00BF3u, 0xD5A79147u, 0x06CA6351u, 0x14292967u,
    0x27B70A85u, 0x2E1B2138u, 0x4D2C6DFCu, 0x53380D13u, 0x650A7354u, 0x766A0ABBu, 0x81C2C92Eu, 0x92722C85u,
    0xA2BFE8A1u, 0xA81A664Bu, 0xC24B8B70u, 0xC76C51A3u, 0xD192E819u, 0xD6990624u, 0xF40E3585u, 0x106AA070u,
    0x19A4C116u, 0x1E376C08u, 0x2748774Cu, 0x34B0BCB5u, 0x391C0CB3u, 0x4ED8AA4Au, 0x5B9CCA4Fu, 0x682E6FF3u,
    0x748F82EEu, 0x78A5636Fu, 0x84C87814u, 0x8CC70208u, 0x90BEFFFAu, 0xA4506CEBu, 0xBEF9A3F7u, 0xC67178F2u,
};

void secure_zero(void *ptr, size_t len)
{
    volatile uint8_t *p = static_cast<volatile uint8_t *>(ptr);
    while (len-- > 0) {
        *p++ = 0;
    }
}

void wipe_string(std::string &s)
{
    if (!s.empty()) {
        secure_zero(s.data(), s.size());
        s.clear();
    }
}

inline uint32_t rotr32(uint32_t x, uint32_t n)
{
    return (x >> n) | (x << (32u - n));
}

void sha256_transform(uint32_t state[8], const uint8_t block[64])
{
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = (static_cast<uint32_t>(block[i * 4]) << 24) |
               (static_cast<uint32_t>(block[i * 4 + 1]) << 16) |
               (static_cast<uint32_t>(block[i * 4 + 2]) << 8) |
               static_cast<uint32_t>(block[i * 4 + 3]);
    }
    for (int i = 16; i < 64; ++i) {
        const uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        const uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }

    uint32_t a = state[0];
    uint32_t b = state[1];
    uint32_t c = state[2];
    uint32_t d = state[3];
    uint32_t e = state[4];
    uint32_t f = state[5];
    uint32_t g = state[6];
    uint32_t h = state[7];

    for (int i = 0; i < 64; ++i) {
        const uint32_t S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        const uint32_t ch = (e & f) ^ ((~e) & g);
        const uint32_t temp1 = h + S1 + ch + SHA256_K[i] + w[i];
        const uint32_t S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        const uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        const uint32_t temp2 = S0 + maj;

        h = g;
        g = f;
        f = e;
        e = d + temp1;
        d = c;
        c = b;
        b = a;
        a = temp1 + temp2;
    }

    state[0] += a;
    state[1] += b;
    state[2] += c;
    state[3] += d;
    state[4] += e;
    state[5] += f;
    state[6] += g;
    state[7] += h;

    secure_zero(w, sizeof(w));
}

void sha256_from_state(const uint32_t init[8], size_t prehashed_bytes, const uint8_t *data, size_t len, uint8_t out[32])
{
    uint32_t st[8];
    std::memcpy(st, init, sizeof(st));

    uint8_t buf[64];
    size_t idx = 0;

    for (size_t i = 0; i < len; ++i) {
        buf[idx++] = data[i];
        if (idx == 64) {
            sha256_transform(st, buf);
            idx = 0;
        }
    }

    buf[idx++] = 0x80u;
    if (idx > 56) {
        while (idx < 64) {
            buf[idx++] = 0x00u;
        }
        sha256_transform(st, buf);
        idx = 0;
    }
    while (idx < 56) {
        buf[idx++] = 0x00u;
    }

    const uint64_t total_bits = static_cast<uint64_t>(prehashed_bytes + len) * 8ULL;
    for (int i = 0; i < 8; ++i) {
        buf[56 + i] = static_cast<uint8_t>((total_bits >> ((7 - i) * 8)) & 0xFFu);
    }
    sha256_transform(st, buf);

    for (int i = 0; i < 8; ++i) {
        out[i * 4] = static_cast<uint8_t>((st[i] >> 24) & 0xFFu);
        out[i * 4 + 1] = static_cast<uint8_t>((st[i] >> 16) & 0xFFu);
        out[i * 4 + 2] = static_cast<uint8_t>((st[i] >> 8) & 0xFFu);
        out[i * 4 + 3] = static_cast<uint8_t>(st[i] & 0xFFu);
    }

    secure_zero(buf, sizeof(buf));
    secure_zero(st, sizeof(st));
}

void hmac_sha256(std::string_view key, std::string_view msg, uint8_t out[32])
{
    uint8_t k_block[64];
    std::memset(k_block, 0, sizeof(k_block));

    if (key.size() > 64) {
        sha256_from_state(SHA256_IV, 0, reinterpret_cast<const uint8_t *>(key.data()), key.size(), k_block);
    } else if (!key.empty()) {
        std::memcpy(k_block, key.data(), key.size());
    }

    uint8_t pad[64];
    uint32_t ipad_st[8];
    uint32_t opad_st[8];

    std::memcpy(ipad_st, SHA256_IV, sizeof(ipad_st));
    for (int i = 0; i < 64; ++i) {
        pad[i] = static_cast<uint8_t>(k_block[i] ^ 0x36u);
    }
    sha256_transform(ipad_st, pad);

    std::memcpy(opad_st, SHA256_IV, sizeof(opad_st));
    for (int i = 0; i < 64; ++i) {
        pad[i] = static_cast<uint8_t>(k_block[i] ^ 0x5Cu);
    }
    sha256_transform(opad_st, pad);

    uint8_t inner[32];
    sha256_from_state(ipad_st, 64, reinterpret_cast<const uint8_t *>(msg.data()), msg.size(), inner);
    sha256_from_state(opad_st, 64, inner, sizeof(inner), out);

    secure_zero(k_block, sizeof(k_block));
    secure_zero(pad, sizeof(pad));
    secure_zero(ipad_st, sizeof(ipad_st));
    secure_zero(opad_st, sizeof(opad_st));
    secure_zero(inner, sizeof(inner));
}

#if SL_HAS_MASTER_SEED
void hmac_sha256_master(std::string_view msg, uint8_t out[32])
{
    uint32_t ipad_st[8];
    uint32_t opad_st[8];

    for (size_t i = 0; i < 8; ++i) {
        const uint8_t p1 = SL_P1[i];
        const uint8_t p2 = SL_P2[i];
        ipad_st[i] = (SL_ENC_IPAD[p1] ^ SL_M1[i]) + SL_S1[i];
        opad_st[i] = (SL_ENC_OPAD[p2] ^ SL_M2[i]) + SL_S2[i];
    }

    uint8_t inner[32];
    sha256_from_state(ipad_st, 64, reinterpret_cast<const uint8_t *>(msg.data()), msg.size(), inner);
    sha256_from_state(opad_st, 64, inner, sizeof(inner), out);

    secure_zero(ipad_st, sizeof(ipad_st));
    secure_zero(opad_st, sizeof(opad_st));
    secure_zero(inner, sizeof(inner));
}
#endif

std::string digest_to_hex_upper(const uint8_t digest[32], size_t chars_len)
{
    static constexpr char HEX[] = "0123456789ABCDEF";
    std::string res;
    res.reserve(chars_len);
    for (size_t i = 0; i < 32 && res.size() < chars_len; ++i) {
        res.push_back(HEX[(digest[i] >> 4) & 0x0Fu]);
        if (res.size() < chars_len) {
            res.push_back(HEX[digest[i] & 0x0Fu]);
        }
    }
    return res;
}

unsigned int ct_equal(std::string_view a, std::string_view b)
{
    if (a.size() != b.size()) {
        return 0u;
    }
    unsigned int diff = 0u;
    for (size_t i = 0; i < a.size(); ++i) {
        diff |= static_cast<unsigned int>(static_cast<uint8_t>(a[i]) ^ static_cast<uint8_t>(b[i]));
    }
    return diff == 0u ? 1u : 0u;
}

std::string read_trimmed_file(const char *path)
{
    std::ifstream fh(path, std::ios::in);
    if (!fh.is_open()) {
        return {};
    }
    std::string raw((std::istreambuf_iterator<char>(fh)), std::istreambuf_iterator<char>());
    size_t start = 0;
    while (start < raw.size() && std::isspace(static_cast<unsigned char>(raw[start]))) {
        ++start;
    }
    size_t end = raw.size();
    while (end > start && std::isspace(static_cast<unsigned char>(raw[end - 1]))) {
        --end;
    }
    std::string out = raw.substr(start, end - start);
    wipe_string(raw);
    return out;
}

bool is_valid_dmi_hwid(std::string_view raw)
{
    std::string cleaned;
    cleaned.reserve(raw.size());
    for (unsigned char ch : raw) {
        if (!std::isspace(ch)) {
            cleaned.push_back(static_cast<char>(std::tolower(ch)));
        }
    }
    if (cleaned.size() < 16) {
        return false;
    }
    if (cleaned == "00000000-0000-0000-0000-000000000000" ||
        cleaned == "ffffffff-ffff-ffff-ffff-ffffffffffff" ||
        cleaned == "03000200-0400-0500-0006-000700080009" ||
        cleaned == "none" ||
        cleaned == "unknown") {
        return false;
    }
    constexpr const char *BOGUS_SUBS[] = {
        "defaultstring",
        "tobefilled",
        "notsettable",
        "notpresent",
    };
    for (const char *sub : BOGUS_SUBS) {
        if (cleaned.find(sub) != std::string::npos) {
            return false;
        }
    }
    return true;
}

std::string resolve_hwid()
{
    std::string val = read_trimmed_file(ENROLLED_HWID_PATH);
    if (!val.empty()) {
        return val;
    }
    val = read_trimmed_file(DMI_UUID_PATH);
    if (!val.empty() && is_valid_dmi_hwid(val)) {
        return val;
    }
    return read_trimmed_file(MACHINE_ID_PATH);
}

std::string format_short_hwid(std::string_view hwid)
{
    std::string alnum;
    alnum.reserve(hwid.size());
    for (unsigned char ch : hwid) {
        if (std::isalnum(ch)) {
            alnum.push_back(static_cast<char>(std::toupper(ch)));
        }
    }
    if (alnum.size() >= 12) {
        return alnum.substr(0, 8) + "-" + alnum.substr(alnum.size() - 4);
    }
    return alnum.empty() ? std::string("UNKNOWN") : alnum;
}

std::string normalize_key(std::string_view raw)
{
    std::string out;
    out.reserve(raw.size());
    for (unsigned char ch : raw) {
        if (std::isalnum(ch)) {
            out.push_back(static_cast<char>(std::toupper(ch)));
        }
    }
    return out;
}

std::string format_utc_bucket(std::time_t ts)
{
    struct tm tm_utc{};
    if (gmtime_r(&ts, &tm_utc) == nullptr) {
        return {};
    }
    char buf[32];
    if (std::strftime(buf, sizeof(buf), "%Y-%m-%d-%H", &tm_utc) == 0) {
        return {};
    }
    return std::string(buf);
}

std::string format_utc_display(std::time_t ts)
{
    struct tm tm_utc{};
    if (gmtime_r(&ts, &tm_utc) == nullptr) {
        return "UNKNOWN UTC";
    }
    char buf[32];
    if (std::strftime(buf, sizeof(buf), "%Y-%m-%d %H:%M UTC", &tm_utc) == 0) {
        return "UNKNOWN UTC";
    }
    return std::string(buf);
}

void log_security(int priority, const char *message)
{
    openlog("sourceless-security", LOG_PID, LOG_USER);
    syslog(priority, "%s", message);
    closelog();
}

void sleep_3s()
{
    struct timespec req{3, 0};
    struct timespec rem{0, 0};
    while (nanosleep(&req, &rem) == -1) {
        req = rem;
    }
}

void touch_file_mode(const char *path, mode_t mode)
{
    const int fd = open(path, O_WRONLY | O_CREAT | O_APPEND, mode);
    if (fd >= 0) {
        close(fd);
    }
    chmod(path, mode);
}

void record_unlock_activation(const char *syslog_msg)
{
    mkdir("/etc/sourceless", 0755);
    chmod("/etc/sourceless", 0755);
    touch_file_mode(TAMPER_FLAG, 0644);

    mkdir("/etc/sourceless/certs", 0700);
    chmod("/etc/sourceless/certs", 0700);
    touch_file_mode(UNLOCK_USED_FLAG, 0600);

    log_security(LOG_WARNING, syslog_msg);
}

} // namespace

int main(int argc, char **argv)
{
    prctl(PR_SET_DUMPABLE, 0, 0, 0, 0);
    struct rlimit rl{0, 0};
    setrlimit(RLIMIT_CORE, &rl);

    if (geteuid() != 0) {
        std::cerr << "Error: sourceless-unlock-verify must run as root.\n";
        return 1;
    }

    const std::string hwid = resolve_hwid();
    const std::string short_hwid = format_short_hwid(hwid);

    if (argc == 2 && std::string_view(argv[1]) == "--info") {
        const std::time_t now = std::time(nullptr);
        std::cout << short_hwid << "|" << format_utc_display(now) << "\n";
        return 0;
    }

    if (argc != 1) {
        return 1;
    }

    std::string raw_line;
    std::getline(std::cin, raw_line);
    std::string candidate = normalize_key(raw_line);
    wipe_string(raw_line);

    const std::time_t now = std::time(nullptr);

#if SL_HAS_MASTER_SEED
    if (candidate.size() == 12) {
        unsigned int master_matched = 0u;
        for (int delta : {0, -1, 1}) {
            const std::string bucket = format_utc_bucket(now + static_cast<std::time_t>(delta) * 3600);
            if (bucket.empty()) {
                continue;
            }
            uint8_t digest[32];

            const std::string global_msg = "MASTER:" + bucket;
            hmac_sha256_master(global_msg, digest);
            std::string global_expected = digest_to_hex_upper(digest, 12);
            master_matched |= ct_equal(candidate, global_expected);
            wipe_string(global_expected);

            if (!hwid.empty()) {
                const std::string dev_msg = "DEVICE:" + short_hwid + ":" + bucket;
                hmac_sha256_master(dev_msg, digest);
                std::string dev_expected = digest_to_hex_upper(digest, 12);
                master_matched |= ct_equal(candidate, dev_expected);
                wipe_string(dev_expected);
            }
            secure_zero(digest, sizeof(digest));
        }

        if (master_matched != 0u) {
            wipe_string(candidate);
            record_unlock_activation("SUPPORT SESSION ACTIVATED VIA OFFLINE MASTER KEY");
            return 0;
        }
    }
#endif

    std::string secret = read_trimmed_file(UNLOCK_KEY_PATH);
    if (secret.empty() || hwid.empty()) {
        wipe_string(secret);
        sleep_3s();
#if SL_HAS_MASTER_SEED
        if (candidate.size() == 12) {
            wipe_string(candidate);
            log_security(LOG_ERR, "FAILED SUPPORT UNLOCK ATTEMPT - Wrong Master Unlock Key");
            return 1;
        }
#endif
        wipe_string(candidate);
        std::cerr << "Device unlock key not yet synchronized with Fleet Console.\n";
        return 2;
    }

    if (candidate.size() != 10) {
        wipe_string(secret);
        sleep_3s();
#if SL_HAS_MASTER_SEED
        if (candidate.size() == 12) {
            wipe_string(candidate);
            log_security(LOG_ERR, "FAILED SUPPORT UNLOCK ATTEMPT - Wrong Master Unlock Key");
            return 1;
        }
#endif
        wipe_string(candidate);
        log_security(LOG_ERR, "FAILED SUPPORT UNLOCK ATTEMPT - Malformed Device Unlock Key");
        return 1;
    }

    unsigned int device_matched = 0u;
    for (int delta : {0, -1, 1}) {
        const std::string bucket = format_utc_bucket(now + static_cast<std::time_t>(delta) * 3600);
        if (bucket.empty()) {
            continue;
        }
        uint8_t digest[32];
        const std::string msg = hwid + ":" + bucket;
        hmac_sha256(secret, msg, digest);
        std::string expected = digest_to_hex_upper(digest, 10);
        device_matched |= ct_equal(candidate, expected);
        wipe_string(expected);
        secure_zero(digest, sizeof(digest));
    }

    wipe_string(secret);
    wipe_string(candidate);

    if (device_matched == 0u) {
        sleep_3s();
        log_security(LOG_ERR, "FAILED SUPPORT UNLOCK ATTEMPT - Wrong Device Unlock Key");
        return 1;
    }

    record_unlock_activation("SUPPORT SESSION ACTIVATED VIA PER-DEVICE UNLOCK KEY");
    return 0;
}
