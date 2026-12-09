// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

// OpenHarmony has no krb5/gssapi in its sysroot. The managed
// System.Net.Security code still P/Invokes the NetSecurityNative_* entry
// points, and NativeAOT links the static archive, so provide a link-time
// stub that fails those calls instead of omitting the library. TLS and
// HTTP keep using OpenSSL; only Negotiate/GSSAPI reports "not supported".

#include <stdint.h>
#include "pal_compiler.h"

#define OHOS_GSS_FAILURE 1u

#define OHOS_GSS_STUB(name) \
    PALEXPORT uint32_t name(void) { return OHOS_GSS_FAILURE; }

OHOS_GSS_STUB(NetSecurityNative_AcceptSecContext)
OHOS_GSS_STUB(NetSecurityNative_AcquireAcceptorCred)
OHOS_GSS_STUB(NetSecurityNative_DeleteSecContext)
OHOS_GSS_STUB(NetSecurityNative_DisplayMajorStatus)
OHOS_GSS_STUB(NetSecurityNative_DisplayMinorStatus)
OHOS_GSS_STUB(NetSecurityNative_EnsureGssInitialized)
OHOS_GSS_STUB(NetSecurityNative_GetUser)
OHOS_GSS_STUB(NetSecurityNative_ImportPrincipalName)
OHOS_GSS_STUB(NetSecurityNative_ImportUserName)
OHOS_GSS_STUB(NetSecurityNative_InitiateCredSpNego)
OHOS_GSS_STUB(NetSecurityNative_InitiateCredWithPassword)
OHOS_GSS_STUB(NetSecurityNative_InitSecContext)
OHOS_GSS_STUB(NetSecurityNative_InitSecContextEx)
OHOS_GSS_STUB(NetSecurityNative_ReleaseCred)
OHOS_GSS_STUB(NetSecurityNative_ReleaseGssBuffer)
OHOS_GSS_STUB(NetSecurityNative_ReleaseName)
OHOS_GSS_STUB(NetSecurityNative_Unwrap)
OHOS_GSS_STUB(NetSecurityNative_Wrap)
OHOS_GSS_STUB(NetSecurityNative_GetMic)
OHOS_GSS_STUB(NetSecurityNative_VerifyMic)

// Managed code uses this as a capability probe; false means NTLM is absent,
// which is the truthful answer for the OHOS sysroot.
PALEXPORT uint32_t NetSecurityNative_IsNtlmInstalled(void) { return 0; }
