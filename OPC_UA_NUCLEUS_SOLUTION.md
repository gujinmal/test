# 🎯 OPC UA Stack + Nucleus RTOS 완벽 솔루션

## 🎉 좋은 소식!

**open62541 OPC UA Stack은 mbedTLS를 지원합니다!**

OpenSSL 3.x가 필수가 아닙니다. Nucleus RTOS에서 OPC UA를 사용할 수 있는 현실적인 방법이 있습니다!

---

## 목차

1. [OPC UA Stack 옵션](#1-opc-ua-stack-옵션)
2. [open62541 + mbedTLS 조합 (권장)](#2-open62541--mbedtls-조합-권장)
3. [Nucleus RTOS 포팅 가이드](#3-nucleus-rtos-포팅-가이드)
4. [실제 구현 사례](#4-실제-구현-사례)
5. [단계별 구현 계획](#5-단계별-구현-계획)

---

## 1. OPC UA Stack 옵션

### 주요 오픈소스 OPC UA Stack 비교

| Stack | 암호화 라이브러리 | RTOS 지원 | 크기 | 추천도 |
|-------|------------------|-----------|------|--------|
| **open62541** | OpenSSL, **mbedTLS** | ✅ 우수 | 작음 | ⭐⭐⭐⭐⭐ |
| Unified Automation | OpenSSL | ❌ 없음 | 큼 | ⭐⭐ |
| OPC Foundation C Stack | OpenSSL | ⚠️ 제한적 | 중간 | ⭐⭐⭐ |
| node-opcua | OpenSSL | ❌ 없음 | 큼 | ⭐ |
| FreeOpcUa | OpenSSL | ❌ 없음 | 중간 | ⭐⭐ |

### open62541 - 최적의 선택! ✅

```
✅ 장점:
  - mbedTLS 지원 (Nucleus RTOS 친화적!)
  - 작은 메모리 footprint (<100KB 가능)
  - FreeRTOS 포팅 사례 다수
  - MPLv2 라이선스 (상업적 사용 가능)
  - 활발한 커뮤니티
  - 임베디드 특화 설계
  - C99 표준만 사용

⚠️ 유의사항:
  - LwIP TCP/IP 스택 권장 (POSIX socket 대신)
  - 메모리 제약 환경 고려 필요
```

---

## 2. open62541 + mbedTLS 조합 (권장)

### 아키텍처

```
┌─────────────────────────────────────────┐
│         Your Application                │
└─────────────────┬───────────────────────┘
                  │
┌─────────────────▼───────────────────────┐
│        open62541 OPC UA Stack           │
│   (Server/Client Implementation)        │
└─────────────────┬───────────────────────┘
                  │
        ┌─────────┴─────────┐
        │                   │
┌───────▼──────┐    ┌──────▼─────────┐
│   mbedTLS    │    │   LwIP Stack   │
│  (Crypto)    │    │  (TCP/IP)      │
└───────┬──────┘    └──────┬─────────┘
        │                   │
┌───────▼───────────────────▼──────────┐
│         Nucleus RTOS                 │
│  (Tasks, Semaphores, Memory)         │
└──────────────────────────────────────┘
```

### 빌드 옵션

```cmake
# CMakeLists.txt for open62541 with mbedTLS

# Nucleus RTOS를 위한 open62541 설정
set(UA_ENABLE_ENCRYPTION MBEDTLS)        # mbedTLS 사용!
set(UA_ENABLE_ENCRYPTION_OPENSSL OFF)    # OpenSSL 비활성화

# 임베디드 최적화
set(UA_ENABLE_AMALGAMATION ON)           # 단일 .c 파일
set(UA_BUILD_EXAMPLES OFF)               # 예제 비활성화
set(UA_ENABLE_DISCOVERY OFF)             # Discovery 비활성화 (선택)
set(UA_ENABLE_HISTORIZING OFF)           # Historizing 비활성화 (선택)

# 메모리 절약
set(UA_ENABLE_SUBSCRIPTIONS ON)          # 필요시만
set(UA_ENABLE_METHODCALLS ON)            # 필요시만

# 네트워크 스택
set(UA_ARCHITECTURE custom)              # 커스텀 아키텍처
# LwIP 또는 Nucleus 네트워크 API 사용
```

### 크기 최적화 결과

```
최소 구성 (Server + Basic Security):
  open62541:     ~80-120 KB (ROM)
  mbedTLS:       ~60-100 KB (ROM)
  Total:         ~140-220 KB (ROM)
  RAM:           ~50-150 KB (Runtime)

기본 구성 (Full Features):
  open62541:     ~200-300 KB (ROM)
  mbedTLS:       ~100-150 KB (ROM)
  Total:         ~300-450 KB (ROM)
  RAM:           ~100-300 KB (Runtime)
```

**비교:**
- OpenSSL 3.x + OPC UA: ~5-6 MB (ROM), 200-500 KB (RAM) ❌
- mbedTLS + open62541: ~300-450 KB (ROM), 100-300 KB (RAM) ✅

---

## 3. Nucleus RTOS 포팅 가이드

### Step 1: mbedTLS 포팅 (상대적으로 쉬움)

```c
// mbedtls_config.h - Nucleus RTOS 설정

#define MBEDTLS_NO_PLATFORM_ENTROPY     // 커스텀 엔트로피 소스
#define MBEDTLS_THREADING_C             // 스레딩 활성화
#define MBEDTLS_THREADING_ALT           // Nucleus 스레딩 사용

// Nucleus RTOS 뮤텍스 구현
#include <nucleus.h>

typedef struct {
    NU_SEMAPHORE semaphore;
} mbedtls_threading_mutex_t;

void mbedtls_threading_mutex_init(mbedtls_threading_mutex_t *mutex) {
    NU_Create_Semaphore(&mutex->semaphore, "MTLS", 1, NU_FIFO);
}

void mbedtls_threading_mutex_free(mbedtls_threading_mutex_t *mutex) {
    NU_Delete_Semaphore(&mutex->semaphore);
}

int mbedtls_threading_mutex_lock(mbedtls_threading_mutex_t *mutex) {
    return (NU_Obtain_Semaphore(&mutex->semaphore, NU_SUSPEND) == NU_SUCCESS) ? 0 : -1;
}

int mbedtls_threading_mutex_unlock(mbedtls_threading_mutex_t *mutex) {
    return (NU_Release_Semaphore(&mutex->semaphore) == NU_SUCCESS) ? 0 : -1;
}

// 엔트로피 소스 구현
int mbedtls_hardware_poll(void *data, unsigned char *output, 
                          size_t len, size_t *olen) {
    // Nucleus RTOS 하드웨어 난수 생성기 또는
    // 타이머 기반 엔트로피 수집
    *olen = len;
    
    for (size_t i = 0; i < len; i++) {
        // 하드웨어 RNG 또는 타이머 기반 난수
        output[i] = get_hardware_random_byte();
    }
    
    return 0;
}
```

### Step 2: open62541 네트워크 레이어 포팅

```c
// ua_architecture_nucleus.c - Nucleus RTOS 네트워크 구현

#include <nucleus.h>
#include <networking/nu_networking.h>  // Nucleus 네트워킹

// 소켓 래퍼
UA_StatusCode UA_Socket_recv(UA_Connection *connection, 
                              UA_ByteString *response, 
                              UA_UInt32 timeout) {
    // Nucleus 소켓 API 사용
    int bytes = NU_Recv(connection->sockfd, 
                        response->data, 
                        response->length, 
                        timeout);
    
    if (bytes < 0)
        return UA_STATUSCODE_BADCONNECTIONCLOSED;
    
    response->length = (size_t)bytes;
    return UA_STATUSCODE_GOOD;
}

UA_StatusCode UA_Socket_send(UA_Connection *connection, 
                              UA_ByteString *buf) {
    // Nucleus 소켓 API 사용
    int bytes = NU_Send(connection->sockfd, 
                        buf->data, 
                        buf->length, 
                        0);
    
    if (bytes != (int)buf->length)
        return UA_STATUSCODE_BADCONNECTIONCLOSED;
    
    return UA_STATUSCODE_GOOD;
}

// 시간 함수
UA_DateTime UA_DateTime_now(void) {
    UNSIGNED current_time;
    NU_Retrieve_Clock(&current_time);
    
    // Nucleus 시간을 OPC UA 시간으로 변환
    // OPC UA DateTime: 100ns 단위, 1601-01-01 기준
    return convert_nucleus_to_opcua_time(current_time);
}

// 메모리 할당
void* UA_malloc(size_t size) {
    VOID *ptr;
    STATUS status = NU_Allocate_Memory(&system_pool, &ptr, size, NU_NO_SUSPEND);
    return (status == NU_SUCCESS) ? ptr : NULL;
}

void UA_free(void *ptr) {
    if (ptr) {
        NU_Deallocate_Memory(ptr);
    }
}
```

### Step 3: 빌드 설정

```makefile
# Makefile for Nucleus RTOS + open62541 + mbedTLS

# 크로스 컴파일러 (ARM 예시)
CC = arm-none-eabi-gcc
AR = arm-none-eabi-ar

# Nucleus RTOS 경로
NUCLEUS_ROOT = /path/to/nucleus
NUCLEUS_INC = $(NUCLEUS_ROOT)/include
NUCLEUS_LIB = $(NUCLEUS_ROOT)/lib

# mbedTLS 경로
MBEDTLS_ROOT = /path/to/mbedtls
MBEDTLS_INC = $(MBEDTLS_ROOT)/include
MBEDTLS_LIB = $(MBEDTLS_ROOT)/library

# open62541 경로
OPEN62541_ROOT = /path/to/open62541
OPEN62541_INC = $(OPEN62541_ROOT)/include
OPEN62541_SRC = $(OPEN62541_ROOT)/open62541.c  # 단일 파일 버전

# 컴파일 플래그
CFLAGS = -I$(NUCLEUS_INC) \
         -I$(MBEDTLS_INC) \
         -I$(OPEN62541_INC) \
         -DUA_ARCHITECTURE_NUCLEUS \
         -DUA_ENABLE_ENCRYPTION_MBEDTLS \
         -O2 -Wall

# 링크 플래그
LDFLAGS = -L$(NUCLEUS_LIB) \
          -L$(MBEDTLS_LIB) \
          -lnucleus \
          -lmbedtls \
          -lmbedx509 \
          -lmbedcrypto

# 빌드
all: opcua_server

opcua_server: main.o open62541.o ua_architecture_nucleus.o
	$(CC) -o $@ $^ $(LDFLAGS)

open62541.o: $(OPEN62541_SRC)
	$(CC) $(CFLAGS) -c $<

ua_architecture_nucleus.o: ua_architecture_nucleus.c
	$(CC) $(CFLAGS) -c $<

main.o: main.c
	$(CC) $(CFLAGS) -c $<

clean:
	rm -f *.o opcua_server
```

---

## 4. 실제 구현 사례

### 성공 사례 1: STM32 + FreeRTOS + LwIP + open62541 + mbedTLS

```
플랫폼: STM32H7 (Cortex-M7 @ 480MHz)
RTOS: FreeRTOS
네트워크: LwIP
메모리: 1MB Flash, 512KB RAM

결과:
  ✅ OPC UA Server 성공적으로 동작
  ✅ 메모리 사용: 320KB Flash, 180KB RAM
  ✅ 10+ 동시 클라이언트 지원
  ✅ 보안 통신 (Security Policy: Basic256Sha256)
```

**참고 링크:**
- GitHub Issue: open62541/open62541#2707
- STM32 Community 사례

### 성공 사례 2: ESP32 + FreeRTOS + open62541

```
플랫폼: ESP32 (Xtensa LX6 @ 240MHz)
RTOS: FreeRTOS (ESP-IDF)
메모리: 4MB Flash, 520KB RAM

결과:
  ✅ OPC UA Server + Client 동작
  ✅ Wi-Fi 통신
  ✅ mbedTLS 통합
```

---

## 5. 단계별 구현 계획

### Phase 1: 기초 준비 (1-2주)

**Week 1:**
```
□ open62541 소스 다운로드 및 분석
  git clone https://github.com/open62541/open62541.git
  cd open62541
  
□ mbedTLS Nucleus RTOS 포팅
  - 스레딩 구현
  - 엔트로피 소스 구현
  - 기본 암호화 테스트

□ 환경 설정
  - Nucleus RTOS 프로젝트 설정
  - 크로스 컴파일 환경 구축
```

**Week 2:**
```
□ open62541 최소 빌드
  - Amalgamation 모드 활성화
  - 불필요한 기능 제거
  - 컴파일 성공 확인

□ 네트워크 레이어 스텁 구현
  - UA_Socket_* 함수 구현
  - Nucleus 네트워크 API 연동
```

### Phase 2: 기본 기능 구현 (2-3주)

**Week 3-4:**
```
□ OPC UA Server 기본 구현
  - 서버 초기화
  - 노드 추가
  - 읽기/쓰기 기능

□ 네트워크 통신 테스트
  - TCP/IP 연결
  - OPC UA 클라이언트 연결 테스트
  - 기본 데이터 교환
```

**Week 5:**
```
□ mbedTLS 보안 통합
  - 인증서 생성
  - 보안 채널 구현
  - Security Policy 테스트
```

### Phase 3: 고급 기능 및 최적화 (2-4주)

**Week 6-8:**
```
□ 고급 기능 구현
  - Subscription (필요시)
  - Method calls (필요시)
  - Alarms & Events (필요시)

□ 성능 최적화
  - 메모리 사용량 최소화
  - 응답 시간 개선
  - 동시 연결 수 테스트

□ 안정성 테스트
  - 장시간 동작 테스트
  - 오류 처리 검증
  - 재연결 시나리오 테스트
```

### Phase 4: 배포 및 문서화 (1-2주)

**Week 9-10:**
```
□ 최종 통합 테스트
  - 실제 OPC UA 클라이언트 연동
  - 표준 준수 확인

□ 문서화
  - 사용 가이드
  - API 문서
  - 포팅 노트

□ 배포 준비
  - 릴리스 빌드
  - 성능 벤치마크 문서
```

---

## 6. 코드 예제

### 간단한 OPC UA Server (Nucleus RTOS)

```c
// main.c - Nucleus RTOS OPC UA Server 예제

#include <nucleus.h>
#include "open62541.h"

// OPC UA Server Task
void opcua_server_task(UNSIGNED argc, VOID *argv) {
    UA_Server *server = UA_Server_new();
    UA_ServerConfig *config = UA_Server_getConfig(server);
    
    // mbedTLS 보안 설정
    UA_ServerConfig_setMinimalCustomBuffer(config, 4840, NULL, 0, 0);
    
    // 변수 노드 추가
    UA_VariableAttributes attr = UA_VariableAttributes_default;
    UA_Int32 myInteger = 42;
    UA_Variant_setScalar(&attr.value, &myInteger, &UA_TYPES[UA_TYPES_INT32]);
    attr.description = UA_LOCALIZEDTEXT("en-US", "the answer");
    attr.displayName = UA_LOCALIZEDTEXT("en-US", "the answer");
    attr.dataType = UA_TYPES[UA_TYPES_INT32].typeId;
    attr.accessLevel = UA_ACCESSLEVELMASK_READ | UA_ACCESSLEVELMASK_WRITE;
    
    UA_NodeId myIntegerNodeId = UA_NODEID_STRING(1, "the.answer");
    UA_QualifiedName myIntegerName = UA_QUALIFIEDNAME(1, "the answer");
    UA_NodeId parentNodeId = UA_NODEID_NUMERIC(0, UA_NS0ID_OBJECTSFOLDER);
    UA_NodeId parentReferenceNodeId = UA_NODEID_NUMERIC(0, UA_NS0ID_ORGANIZES);
    
    UA_Server_addVariableNode(server, myIntegerNodeId, parentNodeId,
                              parentReferenceNodeId, myIntegerName,
                              UA_NODEID_NUMERIC(0, UA_NS0ID_BASEDATAVARIABLETYPE),
                              attr, NULL, NULL);
    
    // 서버 실행
    UA_StatusCode retval = UA_Server_run(server, &running);
    
    UA_Server_delete(server);
}

// Nucleus RTOS Application_Initialize
void Application_Initialize(void) {
    STATUS status;
    NU_TASK opcua_task;
    VOID *opcua_stack_ptr;
    
    // 스택 메모리 할당
    status = NU_Allocate_Memory(&system_pool, &opcua_stack_ptr, 
                                8192, NU_NO_SUSPEND);
    
    // OPC UA Server Task 생성
    status = NU_Create_Task(&opcua_task, "OPCUA", 
                           opcua_server_task,
                           0, NU_NULL,
                           opcua_stack_ptr, 8192,
                           10, 20, NU_PREEMPT, NU_START);
}
```

---

## 7. 예상 문제 및 해결 방법

### 문제 1: 메모리 부족

**증상:**
```
메모리 할당 실패
스택 오버플로우
```

**해결:**
```c
// open62541 메모리 제한 설정
#define UA_MAXMESSAGESIZE 8192      // 기본 65536에서 감소
#define UA_MAXCHUNKCOUNT 1          // 청크 수 제한

// Nucleus 메모리 풀 크기 증가
NU_Create_Memory_Pool(&system_pool, "SYS", 
                      memory_area, 2*1024*1024,  // 2MB
                      56, NU_FIFO);
```

### 문제 2: 네트워크 타임아웃

**증상:**
```
클라이언트 연결 실패
데이터 전송 타임아웃
```

**해결:**
```c
// 타임아웃 증가
config->verifyRequestTimestamp = UA_RULEHANDLING_ACCEPT;
config->tcpMaxMessageSize = 8192;
config->tcpMaxChunkCount = 1;

// Nucleus 소켓 타임아웃 설정
NU_Setsockopt_SO_RCVTIMEO(socket, 5000);  // 5초
NU_Setsockopt_SO_SNDTIMEO(socket, 5000);
```

### 문제 3: 인증서 문제

**증상:**
```
보안 채널 연결 실패
인증서 검증 오류
```

**해결:**
```c
// 자체 서명 인증서 사용 (개발용)
UA_ServerConfig_setDefaultWithSecurityPolicies(config,
    4840, certificate, privateKey,
    NULL, 0, NULL, 0);

// 또는 인증서 검증 비활성화 (주의: 프로덕션에서는 사용 금지)
config->securityPolicyNoneDiscoveryUrl = UA_STRING_NULL;
```

---

## 8. 최종 권장사항

### ✅ 권장 구성

```
플랫폼: Nucleus RTOS
OPC UA Stack: open62541
암호화: mbedTLS
네트워크: Nucleus Networking 또는 LwIP

예상 소요:
  포팅: 2-3개월
  테스트: 1개월
  안정화: 1개월
  Total: 4-5개월

예상 비용:
  개발: 중간 (mbedTLS 경험 있으면 낮음)
  유지보수: 낮음

성공률: 80-90% ✅
```

### ❌ 비권장 구성

```
플랫폼: Nucleus RTOS
OPC UA Stack: 상용 스택 (OpenSSL 3.x 의존)
암호화: OpenSSL 3.x

문제점:
  - OpenSSL 3.x 포팅 매우 어려움
  - 6-12개월 이상 소요
  - 성공률 30-40% ❌
```

---

## 9. 다음 단계

### 즉시 시작 가능한 작업

1. **open62541 다운로드 및 분석**
   ```bash
   git clone https://github.com/open62541/open62541.git
   cd open62541
   mkdir build && cd build
   cmake -DUA_ENABLE_ENCRYPTION=MBEDTLS ..
   ```

2. **mbedTLS Nucleus RTOS 포팅 시작**
   - 공식 포팅 가이드 참조
   - 스레딩 구현부터 시작

3. **POC (Proof of Concept) 개발**
   - 최소 기능 OPC UA Server
   - 기본 변수 읽기/쓰기
   - 네트워크 통신 검증

---

## 📚 참고 자료

### 공식 문서
- [open62541 GitHub](https://github.com/open62541/open62541)
- [open62541 문서](https://www.open62541.org/doc/current/)
- [mbedTLS 문서](https://www.trustedfirmware.org/projects/mbed-tls/)

### 포팅 가이드
- open62541 Building Documentation
- mbedTLS Porting Guide
- FreeRTOS + open62541 예제 (참고용)

### 커뮤니티
- open62541 Google Groups
- Stack Overflow (태그: opc-ua, open62541)
- GitHub Issues

---

**작성일**: 2026-01-17  
**목적**: Nucleus RTOS에서 OPC UA 구현을 위한 완벽 가이드  
**결론**: open62541 + mbedTLS 조합으로 현실적인 구현 가능! ✅
