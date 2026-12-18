// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

#pragma once

#include "pal_compiler.h"

#if defined(TARGET_OPENHARMONY)
#include <openssl/x509.h>

#if defined(__GNUC__)
#define OPENHARMONY_X509_INTERNAL __attribute__((visibility("hidden")))
#else
#define OPENHARMONY_X509_INTERNAL
#endif

// Runtime-internal OpenHarmony X.509 trust backend.
//
// Returns 1 when the OpenHarmony NDK accepted the certificate, 0 when it
// rejected it (the OpenSSL error is set on the store context), and leaves
// *handled at 0 when the input shape is unsupported and the caller must fall
// back to OpenSSL. It is compiled only for OpenHarmony.
OPENHARMONY_X509_INTERNAL int32_t OpenHarmonyX509_TryVerify(X509_STORE_CTX* ctx, int32_t* handled);
#endif
