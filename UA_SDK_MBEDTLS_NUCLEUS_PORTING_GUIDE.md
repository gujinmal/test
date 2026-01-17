# 🚀 Unified Automation SDK + mbedTLS 3.6 + Nucleus RTOS 포팅 실전 가이드

## ✅ 현재 상황 확인

### 구매 완료 항목
- ✅ **Unified Automation High-Performance UA Server SDK** (상용 라이선스 구매 완료)
- ✅ **mbedTLS 3.6.2** (무료, Apache 2.0 라이선스)

### 타겟 플랫폼
- **RTOS**: Nucleus RTOS
- **아키텍처**: ARM (예: Cortex-M, Cortex-A)
- **OPC UA Stack**: Unified Automation HP SDK v3.x
- **암호화 라이브러리**: mbedTLS 3.6+ (OpenSSL 대신)

---

## 📊 최종 아키텍처

```
┌─────────────────────────────────────────────────────┐
│         Your OPC UA Application                      │
├─────────────────────────────────────────────────────┤
│   Unified Automation High-Performance UA SDK        │
│   (구매 완료, AnsiC C99, 단일 스레드 아키텍처)      │
├─────────────────────────────────────────────────────┤
│             mbedTLS 3.6.2 (무료)                     │
│   • Crypto Backend (AES, RSA, SHA, etc.)            │
│   • TLS/DTLS (TCP/UDP 보안 통신)                     │
│   • X.509 Certificate Management                    │
├─────────────────────────────────────────────────────┤
│      Nucleus RTOS Adaptation Layer                  │
│   • Threading (NU_Semaphore, NU_Mutex)              │
│   • Networking (NU_Socket or LwIP)                  │
│   • Memory Management (NU_Allocate_Memory)          │
│   • Time Functions (NU_Retrieve_Clock)              │
├─────────────────────────────────────────────────────┤
│              Nucleus RTOS Kernel                    │
└─────────────────────────────────────────────────────┘
```

---

## 🎯 포팅 로드맵 (10-15주, 2.5-4개월)

### Phase 1: 환경 구축 및 문서 정독 (1주)
- [x] mbedTLS 3.6.2 다운로드 완료
- [ ] UA SDK 평가판 또는 구매 버전 설치
- [ ] UA SDK 문서 정독
  - `docs/porting_guide.md` (백엔드 포팅 가이드)
  - `docs/crypto_backend.md` (mbedTLS 통합)
  - `docs/network_backend.md` (네트워크 백엔드)
  - `docs/platform_backend.md` (RTOS 포팅)

**Action Items:**
```bash
# mbedTLS 빌드 테스트 (Linux 환경에서 먼저)
cd /home/user/webapp/mbedtls
mkdir build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make -j$(nproc)
make test  # 기본 기능 테스트

# UA SDK 다운로드 (예시)
# https://www.unified-automation.com/downloads/opc-ua-development.html
```

---

### Phase 2: mbedTLS 3.6 Nucleus RTOS 포팅 ⭐ (2-3주, **가장 중요**)

#### 2.1 Threading 백엔드 구현

**파일: `mbedtls/include/mbedtls/threading_alt.h`**
```c
#ifndef MBEDTLS_THREADING_ALT_H
#define MBEDTLS_THREADING_ALT_H

#include "nucleus.h"

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief mbedTLS 뮤텍스 컨텍스트 (Nucleus RTOS 세마포어 사용)
 */
typedef struct mbedtls_threading_mutex_t
{
    NU_SEMAPHORE semaphore;
    int is_valid;
} mbedtls_threading_mutex_t;

#ifdef __cplusplus
}
#endif

#endif /* MBEDTLS_THREADING_ALT_H */
```

**파일: `mbedtls/library/threading_nucleus.c`**
```c
#include "mbedtls/threading.h"
#include "nucleus.h"

#if defined(MBEDTLS_THREADING_ALT)

/**
 * @brief 뮤텍스 초기화
 */
void mbedtls_mutex_init(mbedtls_threading_mutex_t *mutex)
{
    if (mutex == NULL)
        return;

    STATUS status = NU_Create_Semaphore(&mutex->semaphore,
                                        "mbedtls_mtx",
                                        1,  /* 초기 카운트: 1 (unlocked) */
                                        NU_FIFO);
    mutex->is_valid = (status == NU_SUCCESS) ? 1 : 0;
}

/**
 * @brief 뮤텍스 해제
 */
void mbedtls_mutex_free(mbedtls_threading_mutex_t *mutex)
{
    if (mutex == NULL || !mutex->is_valid)
        return;

    NU_Delete_Semaphore(&mutex->semaphore);
    mutex->is_valid = 0;
}

/**
 * @brief 뮤텍스 잠금
 */
int mbedtls_mutex_lock(mbedtls_threading_mutex_t *mutex)
{
    if (mutex == NULL || !mutex->is_valid)
        return MBEDTLS_ERR_THREADING_BAD_INPUT_DATA;

    STATUS status = NU_Obtain_Semaphore(&mutex->semaphore, NU_SUSPEND);
    return (status == NU_SUCCESS) ? 0 : MBEDTLS_ERR_THREADING_MUTEX_ERROR;
}

/**
 * @brief 뮤텍스 해제
 */
int mbedtls_mutex_unlock(mbedtls_threading_mutex_t *mutex)
{
    if (mutex == NULL || !mutex->is_valid)
        return MBEDTLS_ERR_THREADING_BAD_INPUT_DATA;

    STATUS status = NU_Release_Semaphore(&mutex->semaphore);
    return (status == NU_SUCCESS) ? 0 : MBEDTLS_ERR_THREADING_MUTEX_ERROR;
}

#endif /* MBEDTLS_THREADING_ALT */
```

**빌드 설정 (`mbedtls_config.h`)**:
```c
/* Threading 활성화 */
#define MBEDTLS_THREADING_C
#define MBEDTLS_THREADING_ALT

/* POSIX pthread 비활성화 */
#undef MBEDTLS_THREADING_PTHREAD
```

---

#### 2.2 엔트로피 소스 구현 (하드웨어 난수 생성기)

**파일: `mbedtls/library/entropy_nucleus.c`**
```c
#include "mbedtls/entropy.h"
#include "nucleus.h"

#if defined(MBEDTLS_ENTROPY_HARDWARE_ALT)

/**
 * @brief 하드웨어 난수 생성 (Nucleus RTOS 예시)
 * 
 * 실제 구현은 타겟 하드웨어의 TRNG(True Random Number Generator)에 따라 다름.
 * 예: ARM Cortex-M의 경우 RNG 레지스터 읽기
 */
int mbedtls_hardware_poll(void *data,
                          unsigned char *output, size_t len, size_t *olen)
{
    (void)data;
    
    /* TODO: 하드웨어 TRNG에서 난수 읽기
     * 예시 (의사 코드):
     * for (size_t i = 0; i < len; i++) {
     *     while (!(RNG->SR & RNG_SR_DRDY));  // 대기
     *     output[i] = (unsigned char)(RNG->DR & 0xFF);
     * }
     */
    
    /* 임시: Nucleus RTOS 시계 기반 엔트로피 (실제 프로덕션에서는 부적합!) */
    UNSIGNED current_time;
    NU_Retrieve_Clock(&current_time);
    
    for (size_t i = 0; i < len; i++) {
        output[i] = (unsigned char)((current_time + i) & 0xFF);
    }
    
    *olen = len;
    return 0;
}

#endif /* MBEDTLS_ENTROPY_HARDWARE_ALT */
```

**중요 경고:**
- 위의 `NU_Retrieve_Clock()` 기반 엔트로피는 **테스트용**입니다.
- **프로덕션 환경**에서는 반드시 하드웨어 TRNG를 사용해야 합니다.
- 예: STM32의 `RNG` 레지스터, NXP의 `TRNG` 모듈 등

---

#### 2.3 메모리 할당 백엔드 (선택 사항)

**파일: `mbedtls/library/platform_nucleus.c`**
```c
#include "mbedtls/platform.h"
#include "nucleus.h"

#if defined(MBEDTLS_PLATFORM_MEMORY)

/* Nucleus RTOS 메모리 풀 (사전 정의 필요) */
extern NU_MEMORY_POOL System_Memory;

void *mbedtls_calloc_nucleus(size_t n, size_t size)
{
    STATUS status;
    void *ptr = NULL;
    size_t total_size = n * size;
    
    if (total_size == 0)
        return NULL;
    
    status = NU_Allocate_Memory(&System_Memory, &ptr, total_size, NU_NO_SUSPEND);
    if (status != NU_SUCCESS)
        return NULL;
    
    /* 0으로 초기화 (calloc 동작) */
    memset(ptr, 0, total_size);
    return ptr;
}

void mbedtls_free_nucleus(void *ptr)
{
    if (ptr != NULL) {
        NU_Deallocate_Memory(ptr);
    }
}

#endif /* MBEDTLS_PLATFORM_MEMORY */
```

**빌드 설정:**
```c
#define MBEDTLS_PLATFORM_MEMORY
#define MBEDTLS_PLATFORM_CALLOC_MACRO  mbedtls_calloc_nucleus
#define MBEDTLS_PLATFORM_FREE_MACRO    mbedtls_free_nucleus
```

---

#### 2.4 시간 함수 백엔드

**파일: `mbedtls/library/platform_time_nucleus.c`**
```c
#include "mbedtls/platform_time.h"
#include "nucleus.h"

#if defined(MBEDTLS_HAVE_TIME_DATE)

/**
 * @brief Nucleus RTOS 시간 가져오기 (초 단위)
 * 
 * Nucleus RTOS는 틱 단위 시계만 제공하므로, 
 * 실제 RTC(Real-Time Clock)가 있다면 RTC 값 사용 권장
 */
mbedtls_time_t mbedtls_time(mbedtls_time_t *t)
{
    UNSIGNED ticks;
    mbedtls_time_t seconds;
    
    /* Nucleus RTOS 틱 가져오기 */
    NU_Retrieve_Clock(&ticks);
    
    /* 틱 -> 초 변환 (예: NU_PLUS_TICKS_PER_SEC = 100) */
    seconds = (mbedtls_time_t)(ticks / NU_PLUS_TICKS_PER_SEC);
    
    if (t != NULL)
        *t = seconds;
    
    return seconds;
}

#endif /* MBEDTLS_HAVE_TIME_DATE */
```

---

### Phase 3: Nucleus RTOS 네트워크 백엔드 구현 (2-3주)

#### 3.1 UA SDK Network Backend API 구현

UA SDK는 플랫폼 독립적인 네트워크 백엔드 API를 제공합니다. 이를 Nucleus Networking 또는 LwIP에 매핑해야 합니다.

**파일: `ua_sdk/stack/platforms/nucleus/uastack_network_nucleus.c`**
```c
#include "opcua_platformdefs.h"
#include "opcua_socket.h"
#include "nucleus.h"
#include "networking/nu_networking.h"  /* Nucleus Networking API */

/**
 * @brief 소켓 생성
 */
OpcUa_StatusCode OpcUa_Socket_Create(
    OpcUa_Socket*   pSocket,
    OpcUa_Boolean   bIPv6,
    OpcUa_Boolean   bNonBlocking)
{
    int sock_fd;
    int domain = bIPv6 ? AF_INET6 : AF_INET;
    
    /* Nucleus 소켓 생성 */
    sock_fd = NU_Socket(domain, NU_TYPE_STREAM, 0);
    if (sock_fd < 0) {
        return OpcUa_BadCommunicationError;
    }
    
    /* Non-blocking 설정 */
    if (bNonBlocking) {
        int flags = NU_Fcntl(sock_fd, NU_GETFL, 0);
        NU_Fcntl(sock_fd, NU_SETFL, flags | NU_NDELAY);
    }
    
    *pSocket = (OpcUa_Socket)sock_fd;
    return OpcUa_Good;
}

/**
 * @brief 소켓 연결
 */
OpcUa_StatusCode OpcUa_Socket_Connect(
    OpcUa_Socket            hSocket,
    const OpcUa_CharA*      sRemoteAddress,
    OpcUa_UInt16            uRemotePort)
{
    struct addr_struct server_addr;
    int sock_fd = (int)hSocket;
    int result;
    
    /* 주소 변환 */
    memset(&server_addr, 0, sizeof(server_addr));
    server_addr.family = NU_FAMILY_IP;
    server_addr.port = uRemotePort;
    
    /* DNS 리졸브 또는 IP 변환 */
    result = NU_Inet_PTON(NU_FAMILY_IP, sRemoteAddress, &server_addr.id.is_ip_addrs);
    if (result <= 0) {
        return OpcUa_BadCommunicationError;
    }
    
    /* 연결 */
    result = NU_Connect(sock_fd, &server_addr, sizeof(server_addr));
    if (result < 0) {
        return OpcUa_BadCommunicationError;
    }
    
    return OpcUa_Good;
}

/**
 * @brief 데이터 송신
 */
OpcUa_StatusCode OpcUa_Socket_Write(
    OpcUa_Socket    hSocket,
    OpcUa_Byte*     pBuffer,
    OpcUa_UInt32    uBufferSize,
    OpcUa_UInt32*   puBytesWritten)
{
    int sock_fd = (int)hSocket;
    int result;
    
    result = NU_Send(sock_fd, (char*)pBuffer, uBufferSize, 0);
    if (result < 0) {
        *puBytesWritten = 0;
        return OpcUa_BadCommunicationError;
    }
    
    *puBytesWritten = (OpcUa_UInt32)result;
    return OpcUa_Good;
}

/**
 * @brief 데이터 수신
 */
OpcUa_StatusCode OpcUa_Socket_Read(
    OpcUa_Socket    hSocket,
    OpcUa_Byte*     pBuffer,
    OpcUa_UInt32    uBufferSize,
    OpcUa_UInt32*   puBytesRead)
{
    int sock_fd = (int)hSocket;
    int result;
    
    result = NU_Recv(sock_fd, (char*)pBuffer, uBufferSize, 0);
    if (result < 0) {
        *puBytesRead = 0;
        return OpcUa_BadCommunicationError;
    } else if (result == 0) {
        /* 연결 종료 */
        *puBytesRead = 0;
        return OpcUa_BadDisconnect;
    }
    
    *puBytesRead = (OpcUa_UInt32)result;
    return OpcUa_Good;
}

/**
 * @brief 소켓 닫기
 */
OpcUa_StatusCode OpcUa_Socket_Close(OpcUa_Socket hSocket)
{
    int sock_fd = (int)hSocket;
    NU_Close_Socket(sock_fd);
    return OpcUa_Good;
}

/**
 * @brief Select/Poll (타임아웃 대기)
 */
OpcUa_StatusCode OpcUa_Socket_Select(
    OpcUa_Socket*   pSockets,
    OpcUa_UInt32    nSockets,
    OpcUa_UInt32    uTimeout,
    OpcUa_UInt32*   puReady)
{
    FD_SET read_fds;
    struct NU_TIMEVAL tv;
    int max_fd = 0;
    int result;
    
    NU_FD_ZERO(&read_fds);
    for (OpcUa_UInt32 i = 0; i < nSockets; i++) {
        int fd = (int)pSockets[i];
        NU_FD_SET(fd, &read_fds);
        if (fd > max_fd) max_fd = fd;
    }
    
    tv.tv_sec = uTimeout / 1000;
    tv.tv_usec = (uTimeout % 1000) * 1000;
    
    result = NU_Select(max_fd + 1, &read_fds, NULL, NULL, &tv);
    if (result < 0) {
        return OpcUa_BadCommunicationError;
    }
    
    *puReady = (OpcUa_UInt32)result;
    return OpcUa_Good;
}
```

---

### Phase 4: UA SDK Platform Backend 구현 (1-2주)

**파일: `ua_sdk/stack/platforms/nucleus/uastack_platform_nucleus.c`**
```c
#include "opcua_platformdefs.h"
#include "nucleus.h"

/**
 * @brief 플랫폼 초기화
 */
OpcUa_StatusCode OpcUa_Platform_Initialize(OpcUa_Void* pContext)
{
    (void)pContext;
    
    /* mbedTLS 초기화 (필요 시) */
    /* Nucleus RTOS 특정 초기화 */
    
    return OpcUa_Good;
}

/**
 * @brief 플랫폼 종료
 */
OpcUa_StatusCode OpcUa_Platform_Cleanup(OpcUa_Void)
{
    /* 리소스 정리 */
    return OpcUa_Good;
}

/**
 * @brief 현재 시간 가져오기 (밀리초)
 */
OpcUa_UInt32 OpcUa_Platform_GetTickCount(OpcUa_Void)
{
    UNSIGNED ticks;
    NU_Retrieve_Clock(&ticks);
    
    /* 틱 -> 밀리초 변환 */
    return (OpcUa_UInt32)((ticks * 1000) / NU_PLUS_TICKS_PER_SEC);
}

/**
 * @brief 메모리 할당
 */
OpcUa_Void* OpcUa_Platform_Alloc(OpcUa_UInt32 nSize)
{
    void *ptr = NULL;
    NU_Allocate_Memory(&System_Memory, &ptr, nSize, NU_NO_SUSPEND);
    return ptr;
}

/**
 * @brief 메모리 해제
 */
OpcUa_Void OpcUa_Platform_Free(OpcUa_Void* pMemory)
{
    if (pMemory != NULL) {
        NU_Deallocate_Memory(pMemory);
    }
}

/**
 * @brief 뮤텍스 생성
 */
OpcUa_StatusCode OpcUa_Mutex_Create(OpcUa_Mutex* phMutex)
{
    NU_SEMAPHORE *sem = (NU_SEMAPHORE*)OpcUa_Platform_Alloc(sizeof(NU_SEMAPHORE));
    if (sem == NULL) {
        return OpcUa_BadOutOfMemory;
    }
    
    STATUS status = NU_Create_Semaphore(sem, "opcua_mtx", 1, NU_FIFO);
    if (status != NU_SUCCESS) {
        OpcUa_Platform_Free(sem);
        return OpcUa_Bad;
    }
    
    *phMutex = (OpcUa_Mutex)sem;
    return OpcUa_Good;
}

/**
 * @brief 뮤텍스 삭제
 */
OpcUa_Void OpcUa_Mutex_Delete(OpcUa_Mutex* phMutex)
{
    if (phMutex != NULL && *phMutex != NULL) {
        NU_SEMAPHORE *sem = (NU_SEMAPHORE*)*phMutex;
        NU_Delete_Semaphore(sem);
        OpcUa_Platform_Free(sem);
        *phMutex = NULL;
    }
}

/**
 * @brief 뮤텍스 잠금
 */
OpcUa_Void OpcUa_Mutex_Lock(OpcUa_Mutex hMutex)
{
    NU_SEMAPHORE *sem = (NU_SEMAPHORE*)hMutex;
    NU_Obtain_Semaphore(sem, NU_SUSPEND);
}

/**
 * @brief 뮤텍스 해제
 */
OpcUa_Void OpcUa_Mutex_Unlock(OpcUa_Mutex hMutex)
{
    NU_SEMAPHORE *sem = (NU_SEMAPHORE*)hMutex;
    NU_Release_Semaphore(sem);
}
```

---

### Phase 5: 통합 및 테스트 (2-3주)

#### 5.1 최소 OPC UA Server 예제

**파일: `examples/minimal_ua_server.c`**
```c
#include "uaserver.h"
#include "nucleus.h"

/* UA Server 핸들 */
static UaServer *g_pServer = NULL;

/**
 * @brief OPC UA Server 초기화
 */
int ua_server_init(void)
{
    UaStatus status;
    
    /* UA SDK 플랫폼 초기화 */
    status = UaServer_Initialize();
    if (!OpcUa_IsGood(status)) {
        return -1;
    }
    
    /* Server 생성 */
    g_pServer = UaServer_Create();
    if (g_pServer == NULL) {
        return -1;
    }
    
    /* Endpoint 설정 */
    UaServer_AddEndpoint(g_pServer, "opc.tcp://0.0.0.0:4840", OpcUa_MessageSecurityMode_None, NULL);
    
    /* Server 시작 */
    status = UaServer_Start(g_pServer);
    if (!OpcUa_IsGood(status)) {
        return -1;
    }
    
    printf("[UA Server] Started on port 4840\n");
    return 0;
}

/**
 * @brief Nucleus RTOS Task Entry Point
 */
void ua_server_task(UNSIGNED argc, VOID *argv)
{
    (void)argc;
    (void)argv;
    
    if (ua_server_init() != 0) {
        printf("[UA Server] Initialization failed!\n");
        return;
    }
    
    /* 메인 루프 */
    while (1) {
        /* UA SDK는 내부적으로 네트워크 이벤트 처리 */
        NU_Sleep(100);  /* 100 틱 대기 */
    }
}

/**
 * @brief Application Entry Point
 */
void Application_Initialize(NU_MEMORY_POOL *mem_pool, NU_MEMORY_POOL *uncached_mem_pool)
{
    STATUS status;
    NU_TASK ua_task;
    static UNSIGNED ua_stack[4096];  /* 16KB 스택 */
    
    (void)uncached_mem_pool;
    
    /* UA Server Task 생성 */
    status = NU_Create_Task(&ua_task, "UAServer", ua_server_task,
                            0, NULL,
                            ua_stack, sizeof(ua_stack),
                            10,  /* Priority */
                            20,  /* Time slice */
                            NU_PREEMPT, NU_START);
    
    if (status != NU_SUCCESS) {
        printf("[Error] Failed to create UA Server task: %d\n", status);
    }
}
```

---

#### 5.2 빌드 스크립트 (CMake 또는 Makefile)

**파일: `CMakeLists.txt`**
```cmake
cmake_minimum_required(VERSION 3.10)
project(UAServer_Nucleus C)

# Nucleus RTOS SDK 경로
set(NUCLEUS_SDK_PATH "/path/to/nucleus_rtos_sdk")

# mbedTLS 경로
set(MBEDTLS_PATH "${CMAKE_SOURCE_DIR}/mbedtls")

# UA SDK 경로
set(UASDK_PATH "${CMAKE_SOURCE_DIR}/unified-automation-sdk")

# 컴파일러 설정 (ARM Cross Compiler)
set(CMAKE_C_COMPILER arm-none-eabi-gcc)
set(CMAKE_C_FLAGS "-mcpu=cortex-m4 -mthumb -O2 -g")

# Include Directories
include_directories(
    ${NUCLEUS_SDK_PATH}/include
    ${MBEDTLS_PATH}/include
    ${UASDK_PATH}/include
)

# mbedTLS 라이브러리
add_subdirectory(${MBEDTLS_PATH} mbedtls_build)

# UA Server 애플리케이션
add_executable(ua_server_nucleus
    examples/minimal_ua_server.c
    mbedtls/library/threading_nucleus.c
    mbedtls/library/entropy_nucleus.c
    mbedtls/library/platform_nucleus.c
    ua_sdk/stack/platforms/nucleus/uastack_network_nucleus.c
    ua_sdk/stack/platforms/nucleus/uastack_platform_nucleus.c
)

target_link_libraries(ua_server_nucleus
    mbedtls
    mbedx509
    mbedcrypto
    uastack_static  # UA SDK 라이브러리
    nucleus_rtos    # Nucleus RTOS 라이브러리
)
```

---

### Phase 6: 최적화 및 안정화 (2-3주)

#### 6.1 메모리 최적화
- **mbedTLS 설정 최적화**: `mbedtls_config.h`에서 불필요한 암호화 알고리즘 비활성화
- **UA SDK 설정**: `opcua_config.h`에서 최대 동시 연결 수, 버퍼 크기 등 조정
- **스택 크기 조정**: 프로파일링 후 Task 스택 크기 최적화

#### 6.2 보안 테스트
- [ ] TLS 1.2/1.3 연결 테스트
- [ ] X.509 인증서 생성 및 검증
- [ ] 암호화 모드 테스트 (AES-128-CBC, AES-256-GCM, SHA-256)
- [ ] 클라이언트 인증 (Client Certificate)

#### 6.3 성능 프로파일링
- [ ] CPU 사용률 측정
- [ ] 메모리 사용량 (Heap, Stack)
- [ ] 네트워크 처리량 (Throughput)
- [ ] 응답 시간 (Latency)

---

## 📋 체크리스트

### mbedTLS 포팅
- [ ] Threading 백엔드 (NU_Semaphore) 구현
- [ ] 엔트로피 소스 (하드웨어 TRNG) 구현
- [ ] 메모리 할당 백엔드 (NU_Allocate_Memory)
- [ ] 시간 함수 (NU_Retrieve_Clock)
- [ ] 빌드 및 단위 테스트 (AES, SHA-256, RSA)

### UA SDK 포팅
- [ ] Network Backend (소켓, 연결, 송수신, select)
- [ ] Platform Backend (시간, 메모리, 뮤텍스)
- [ ] Crypto Backend (mbedTLS 통합)
- [ ] 최소 Server 예제 실행

### 통합 테스트
- [ ] OPC UA Server 시작 성공
- [ ] OPC UA Client 연결 (UaExpert 등)
- [ ] 변수 읽기/쓰기
- [ ] TLS 보안 연결
- [ ] 인증서 검증
- [ ] 장기 안정성 테스트 (24시간 이상)

---

## 🔧 빌드 명령어

### 1. mbedTLS 빌드
```bash
cd /home/user/webapp/mbedtls
mkdir build && cd build

# Nucleus RTOS용 설정 (Cross Compile)
cmake -DCMAKE_TOOLCHAIN_FILE=../cmake/nucleus-arm-toolchain.cmake \
      -DENABLE_TESTING=OFF \
      -DUSE_SHARED_MBEDTLS_LIBRARY=OFF \
      ..

make -j$(nproc)
```

### 2. UA Server 빌드
```bash
cd /home/user/webapp
mkdir build && cd build
cmake ..
make -j$(nproc)
```

### 3. 타겟 보드로 플래싱
```bash
# 예시: OpenOCD 사용 (STM32)
openocd -f interface/stlink-v2.cfg \
        -f target/stm32f4x.cfg \
        -c "program ua_server_nucleus.elf verify reset exit"
```

---

## 📚 참고 문서

### Unified Automation
- [High-Performance UA Server SDK](https://www.unified-automation.com/products/server-sdk/highperf-ua-server-sdk.html)
- [Porting Guide](https://documentation.unified-automation.com/) (SDK 내 `docs/` 폴더)

### mbedTLS
- [Porting Guide](https://mbed-tls.readthedocs.io/en/latest/kb/how-to/how-do-i-port-mbed-tls-to-a-new-environment-OS/)
- [Configuration](https://mbed-tls.readthedocs.io/en/latest/kb/compiling-and-building/how-do-i-configure-mbedtls/)
- [GitHub Repository](https://github.com/Mbed-TLS/mbedtls)

### Nucleus RTOS
- Nucleus RTOS User Guide
- Nucleus Networking Developer's Guide

---

## 🆘 문제 해결 (Troubleshooting)

### 문제 1: mbedTLS Threading 빌드 오류
```
error: 'mbedtls_threading_mutex_t' has no member named 'semaphore'
```
**해결**: `MBEDTLS_THREADING_ALT` 활성화 확인 및 `threading_alt.h` 경로 확인

### 문제 2: 엔트로피 부족 오류
```
mbedtls_entropy_func() returned -0x003A (MBEDTLS_ERR_ENTROPY_NO_SOURCES_DEFINED)
```
**해결**: 하드웨어 TRNG 구현 또는 `MBEDTLS_ENTROPY_HARDWARE_ALT` 활성화

### 문제 3: UA Server 시작 실패
```
OpcUa_BadCommunicationError
```
**해결**: 네트워크 백엔드 소켓 함수 로그 확인, Nucleus Networking 초기화 상태 확인

### 문제 4: 메모리 부족
```
NU_Allocate_Memory() returned NU_NO_MEMORY
```
**해결**: Nucleus 메모리 풀 크기 증가 또는 mbedTLS/UA SDK 메모리 설정 최적화

---

## 💰 비용 및 시간 요약

| 항목 | 비용 | 시간 | 비고 |
|------|------|------|------|
| UA SDK 라이선스 | **이미 구매 완료** | - | ✅ |
| mbedTLS 3.6 | **무료 (Apache 2.0)** | - | ✅ |
| mbedTLS 포팅 | 개발 인건비 | 2-3주 | Threading, Entropy, Platform |
| UA SDK 포팅 | 개발 인건비 | 3-5주 | Network, Platform, Crypto Backend |
| 통합 및 테스트 | 개발 인건비 | 2-3주 | 보안 테스트, 안정성 테스트 |
| **총 예상 시간** | - | **10-15주 (2.5-4개월)** | - |
| **총 예상 비용** | **€25,000-€40,000** | - | 인건비만 (라이선스 제외) |

---

## ✅ 다음 단계

1. **UA SDK 문서 정독** (`docs/porting_guide.md`, `docs/mbedtls_integration.md`)
2. **mbedTLS 기본 빌드 테스트** (Linux 환경에서 먼저)
3. **Nucleus RTOS Threading 백엔드 구현 시작**
4. **하드웨어 TRNG 드라이버 확인 및 통합**
5. **네트워크 백엔드 구현** (Nucleus Networking API)

---

## 📞 추가 도움이 필요하신가요?

구체적인 코드 구현이나 디버깅이 필요하시면 언제든 문의해주세요!

- UA SDK의 특정 API 사용법
- mbedTLS 고급 설정
- Nucleus RTOS 최적화
- 성능 프로파일링

**프로젝트 성공을 기원합니다! 🚀**
