#include "CSMC.h"

#include <IOKit/IOKitLib.h>
#include <math.h>
#include <pthread.h>
#include <string.h>

#define KERNEL_INDEX_SMC 2

#define SMC_CMD_READ_BYTES 5
#define SMC_CMD_WRITE_BYTES 6
#define SMC_CMD_READ_INDEX 8
#define SMC_CMD_READ_KEYINFO 9

typedef struct {
    char major;
    char minor;
    char build;
    char reserved[1];
    uint16_t release;
} SMCVersion;

typedef struct {
    uint16_t version;
    uint16_t length;
    uint32_t cpuPLimit;
    uint32_t gpuPLimit;
    uint32_t memPLimit;
} SMCPLimitData;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    char dataAttributes;
} SMCKeyInfoData;

typedef struct {
    uint32_t key;
    SMCVersion vers;
    SMCPLimitData pLimitData;
    SMCKeyInfoData keyInfo;
    char result;
    char status;
    char data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCKeyData;

static io_connect_t g_conn = 0;
static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;

uint32_t smc_fourcc(const char *key) {
    if (!key) return 0;
    uint32_t result = 0;
    for (int i = 0; i < 4; i++) {
        result <<= 8;
        if (key[i]) result |= (uint8_t)key[i];
    }
    return result;
}

static void fourcc_string(uint32_t value, char *out) {
    out[0] = (char)((value >> 24) & 0xff);
    out[1] = (char)((value >> 16) & 0xff);
    out[2] = (char)((value >> 8) & 0xff);
    out[3] = (char)(value & 0xff);
    out[4] = '\0';
}

static int open_locked(void) {
    if (g_conn) return 0;
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!service) return -1;
    kern_return_t result = IOServiceOpen(service, mach_task_self(), 0, &g_conn);
    IOObjectRelease(service);
    if (result != kIOReturnSuccess) {
        g_conn = 0;
        return (int)result;
    }
    return 0;
}

int smc_open(void) {
    pthread_mutex_lock(&g_lock);
    int result = open_locked();
    pthread_mutex_unlock(&g_lock);
    return result;
}

void smc_close(void) {
    pthread_mutex_lock(&g_lock);
    if (g_conn) {
        IOServiceClose(g_conn);
        g_conn = 0;
    }
    pthread_mutex_unlock(&g_lock);
}

int smc_is_open(void) {
    pthread_mutex_lock(&g_lock);
    int open = g_conn != 0;
    pthread_mutex_unlock(&g_lock);
    return open;
}

static int read_key_info_locked(uint32_t key, SMCKeyInfoData *info) {
    SMCKeyData input;
    SMCKeyData output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    size_t output_size = sizeof(output);
    input.key = key;
    input.data8 = SMC_CMD_READ_KEYINFO;
    kern_return_t kr = IOConnectCallStructMethod(g_conn, KERNEL_INDEX_SMC, &input, sizeof(input), &output, &output_size);
    if (kr != kIOReturnSuccess) return (int)kr;
    if (output.result) return output.result;
    *info = output.keyInfo;
    return 0;
}

static int read_locked(const char *key, uint8_t *bytes, uint32_t *size, uint32_t *type) {
    if (!key || !bytes || !size) return -2;
    if (strlen(key) < 4) return -3;
    int rc = open_locked();
    if (rc) return rc;
    uint32_t code = smc_fourcc(key);
    SMCKeyInfoData info;
    rc = read_key_info_locked(code, &info);
    if (rc) return rc;
    if (info.dataSize > 32) return -4;

    SMCKeyData input;
    SMCKeyData output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    size_t output_size = sizeof(output);
    input.key = code;
    input.keyInfo.dataSize = info.dataSize;
    input.data8 = SMC_CMD_READ_BYTES;
    kern_return_t kr = IOConnectCallStructMethod(g_conn, KERNEL_INDEX_SMC, &input, sizeof(input), &output, &output_size);
    if (kr != kIOReturnSuccess) return (int)kr;
    if (output.result) return output.result;
    memcpy(bytes, output.bytes, info.dataSize);
    *size = info.dataSize;
    if (type) *type = info.dataType;
    return 0;
}

int smc_read(const char *key, uint8_t *bytes, uint32_t *size, uint32_t *type) {
    pthread_mutex_lock(&g_lock);
    int result = read_locked(key, bytes, size, type);
    pthread_mutex_unlock(&g_lock);
    return result;
}

int smc_write(const char *key, const uint8_t *bytes, uint32_t size, uint32_t type) {
    if (!key || !bytes || size == 0 || size > 32) return -2;
    if (strlen(key) < 4) return -3;
    pthread_mutex_lock(&g_lock);
    int rc = open_locked();
    if (rc) {
        pthread_mutex_unlock(&g_lock);
        return rc;
    }
    SMCKeyData input;
    SMCKeyData output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    size_t output_size = sizeof(output);
    input.key = smc_fourcc(key);
    input.keyInfo.dataSize = size;
    input.keyInfo.dataType = type;
    input.data8 = SMC_CMD_WRITE_BYTES;
    memcpy(input.bytes, bytes, size);
    kern_return_t kr = IOConnectCallStructMethod(g_conn, KERNEL_INDEX_SMC, &input, sizeof(input), &output, &output_size);
    pthread_mutex_unlock(&g_lock);
    if (kr != kIOReturnSuccess) return (int)kr;
    if (output.result) return output.result;
    return 0;
}

uint32_t smc_key_count(void) {
    uint8_t bytes[4];
    uint32_t size = 0;
    uint32_t type = 0;
    if (smc_read("#KEY", bytes, &size, &type) != 0 || size != 4) return 0;
    return ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) | ((uint32_t)bytes[2] << 8) | bytes[3];
}

int smc_key_at(uint32_t index, char *out_key) {
    if (!out_key) return -2;
    pthread_mutex_lock(&g_lock);
    int rc = open_locked();
    if (rc) {
        pthread_mutex_unlock(&g_lock);
        return rc;
    }
    SMCKeyData input;
    SMCKeyData output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    size_t output_size = sizeof(output);
    input.data8 = SMC_CMD_READ_INDEX;
    input.data32 = index;
    kern_return_t kr = IOConnectCallStructMethod(g_conn, KERNEL_INDEX_SMC, &input, sizeof(input), &output, &output_size);
    pthread_mutex_unlock(&g_lock);
    if (kr != kIOReturnSuccess) return (int)kr;
    if (output.result) return output.result;
    fourcc_string(output.key, out_key);
    return 0;
}

double smc_decode(uint32_t type, const uint8_t *bytes, uint32_t size) {
    char code[5];
    fourcc_string(type, code);
    if (!bytes || size == 0) return NAN;

    if (!memcmp(code, "flt ", 4) && size == 4) {
        float value;
        memcpy(&value, bytes, 4);
        return (double)value;
    }
    if (!memcmp(code, "sp78", 4) && size == 2) {
        int16_t raw = (int16_t)(((uint16_t)bytes[0] << 8) | bytes[1]);
        return raw / 256.0;
    }
    if (!memcmp(code, "fpe2", 4) && size == 2) {
        return (((uint16_t)bytes[0] << 8) | bytes[1]) / 4.0;
    }
    if (!memcmp(code, "fp88", 4) && size == 2) {
        return (int16_t)(((uint16_t)bytes[0] << 8) | bytes[1]) / 256.0;
    }
    if (!memcmp(code, "ui8 ", 4) && size >= 1) return bytes[0];
    if (!memcmp(code, "ui16", 4) && size >= 2) return ((uint16_t)bytes[0] << 8) | bytes[1];
    if (!memcmp(code, "ui32", 4) && size >= 4) {
        return (double)(((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) | ((uint32_t)bytes[2] << 8) | bytes[3]);
    }
    if (!memcmp(code, "si8 ", 4) && size >= 1) return (int8_t)bytes[0];
    if (!memcmp(code, "si16", 4) && size >= 2) return (int16_t)(((uint16_t)bytes[0] << 8) | bytes[1]);
    if (!memcmp(code, "si32", 4) && size >= 4) {
        return (int32_t)(((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) | ((uint32_t)bytes[2] << 8) | bytes[3]);
    }
    if (!memcmp(code, "pwm ", 4) && size == 2) {
        return (((uint16_t)bytes[0] << 8) | bytes[1]) * 100.0 / 65536.0;
    }
    return NAN;
}
