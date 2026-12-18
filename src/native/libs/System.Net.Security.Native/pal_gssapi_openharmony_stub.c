// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

// OpenHarmony has no krb5/gssapi in its sysroot. The managed
// System.Net.Security code still P/Invokes the NetSecurityNative_* entry
// points, and NativeAOT links the static archive, so provide a link-time
// stub that fails those calls instead of omitting the library. TLS and
// HTTP keep using OpenSSL; only Negotiate/GSSAPI reports "not supported".

#include <stdint.h>
#include "pal_compiler.h"

#define OPENHARMONY_GSS_FAILURE 1u

#define OPENHARMONY_GSS_STUB(name) \
    PALEXPORT uint32_t name(void) { return OPENHARMONY_GSS_FAILURE; }

OPENHARMONY_GSS_STUB(NetSecurityNative_AcceptSecContext)
OPENHARMONY_GSS_STUB(NetSecurityNative_AcquireAcceptorCred)
OPENHARMONY_GSS_STUB(NetSecurityNative_DeleteSecContext)
OPENHARMONY_GSS_STUB(NetSecurityNative_DisplayMajorStatus)
OPENHARMONY_GSS_STUB(NetSecurityNative_DisplayMinorStatus)
OPENHARMONY_GSS_STUB(NetSecurityNative_EnsureGssInitialized)
OPENHARMONY_GSS_STUB(NetSecurityNative_GetUser)
OPENHARMONY_GSS_STUB(NetSecurityNative_ImportPrincipalName)
OPENHARMONY_GSS_STUB(NetSecurityNative_ImportUserName)
OPENHARMONY_GSS_STUB(NetSecurityNative_InitiateCredSpNego)
OPENHARMONY_GSS_STUB(NetSecurityNative_InitiateCredWithPassword)
OPENHARMONY_GSS_STUB(NetSecurityNative_InitSecContext)
OPENHARMONY_GSS_STUB(NetSecurityNative_InitSecContextEx)
OPENHARMONY_GSS_STUB(NetSecurityNative_ReleaseCred)
OPENHARMONY_GSS_STUB(NetSecurityNative_ReleaseGssBuffer)
OPENHARMONY_GSS_STUB(NetSecurityNative_ReleaseName)
OPENHARMONY_GSS_STUB(NetSecurityNative_Unwrap)
OPENHARMONY_GSS_STUB(NetSecurityNative_Wrap)
OPENHARMONY_GSS_STUB(NetSecurityNative_GetMic)
OPENHARMONY_GSS_STUB(NetSecurityNative_VerifyMic)

// Managed code uses this as a capability probe; false means NTLM is absent,
// which is the truthful answer for the OpenHarmony sysroot.
PALEXPORT uint32_t NetSecurityNative_IsNtlmInstalled(void) { return 0; }
