/* glob and globfree for Android API levels below 28.
 *
 * The NDK has glob.h for every API level, but it only declares glob() and globfree() from API 28 on.
 * tar uses them to split the value of some options into words, and for that a version that finds
 * nothing is enough. This way the program also starts on Android 8.
 */
#ifndef TERM_GLOB_SHIM_H
#define TERM_GLOB_SHIM_H

#include <glob.h>

#ifdef __cplusplus
extern "C" {
#endif

int glob(const char *pattern, int flags, int (*error_callback)(const char *, int), glob_t *result);
void globfree(glob_t *result);

#ifdef __cplusplus
}
#endif

#endif