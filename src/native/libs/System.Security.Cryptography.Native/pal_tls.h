// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

#pragma once

#include "pal_compiler.h"

#include <openssl/ssl.h>

#if defined(__GNUC__)
#define PAL_TLS_INTERNAL __attribute__((visibility("hidden")))
#else
#define PAL_TLS_INTERNAL
#endif

// Runtime-internal TLS backend boundary. Today the only backend is OpenSSL;
// the managed SslStream ABI still passes SSL_CTX*/SSL*, so this is a lifecycle
// and I/O seam rather than a fully opaque handle. A future platform backend
// (OH_TlsClient_*) can grow behind it once the handle type is made opaque.

PAL_TLS_INTERNAL SSL_CTX* PalTlsContextCreate(const SSL_METHOD* method);
PAL_TLS_INTERNAL void PalTlsContextDestroy(SSL_CTX* ctx);
PAL_TLS_INTERNAL SSL* PalTlsCreate(SSL_CTX* ctx);
PAL_TLS_INTERNAL void PalTlsDestroy(SSL* ssl);
PAL_TLS_INTERNAL int32_t PalTlsRead(SSL* ssl, void* buf, int32_t num);
PAL_TLS_INTERNAL int32_t PalTlsWrite(SSL* ssl, const void* buf, int32_t num);
PAL_TLS_INTERNAL int32_t PalTlsShutdown(SSL* ssl);
