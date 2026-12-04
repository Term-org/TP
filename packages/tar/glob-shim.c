#include "glob-shim.h"

#include <string.h>

int glob(const char *pattern, int flags, int (*error_callback)(const char *, int), glob_t *result)
{
    (void) pattern;
    (void) flags;
    (void) error_callback;
    memset(result, 0, sizeof(*result));
    return GLOB_NOMATCH;
}

void globfree(glob_t *result)
{
    (void) result;
}