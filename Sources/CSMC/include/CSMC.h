#ifndef CSMC_H
#define CSMC_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Opens the AppleSMC user client. Returns 0 on success.
int smc_open(void);
void smc_close(void);
int smc_is_open(void);

/// Read a four-character SMC key. Returns 0 on success, a positive SMC result
/// code, or a negative kernel return code.
int smc_read(const char *key, uint8_t *bytes, uint32_t *size, uint32_t *type);

/// Write a key. This requires root privileges.
int smc_write(const char *key, const uint8_t *bytes, uint32_t size, uint32_t type);

/// Total number of keys exposed by the SMC.
uint32_t smc_key_count(void);

/// Gets the key at an index. out_key must have room for 5 bytes.
int smc_key_at(uint32_t index, char *out_key);

/// Decodes the numeric value of an SMC key. Returns NAN for unsupported types.
double smc_decode(uint32_t type, const uint8_t *bytes, uint32_t size);

/// Utility: make a four-character code from a string.
uint32_t smc_fourcc(const char *key);

#ifdef __cplusplus
}
#endif

#endif
