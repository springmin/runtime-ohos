// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

#include "pal_tls.h"

#include "openssl.h"

SSL_CTX* PalTlsContextCreate(const SSL_METHOD* method)
{
    return SSL_CTX_new(method);
}

void PalTlsContextDestroy(SSL_CTX* ctx)
{
    if (ctx != NULL)
    {
        SSL_CTX_free(ctx);
    }
}

SSL* PalTlsCreate(SSL_CTX* ctx)
{
    return SSL_new(ctx);
}

void PalTlsDestroy(SSL* ssl)
{
    if (ssl != NULL)
    {
        SSL_free(ssl);
    }
}

int32_t PalTlsRead(SSL* ssl, void* buf, int32_t num)
{
    return SSL_read(ssl, buf, num);
}

int32_t PalTlsWrite(SSL* ssl, const void* buf, int32_t num)
{
    return SSL_write(ssl, buf, num);
}

int32_t PalTlsShutdown(SSL* ssl)
{
    return SSL_shutdown(ssl);
}
