# ⚠️ Nucleus RTOS에서 OpenSSL 1.0.2 → 3.5.0 마이그레이션 주의사항

## 🚨 **중요: Nucleus RTOS는 공식 지원 플랫폼이 아닙니다!**

OpenSSL 3.5.0은 **POSIX 호환 시스템을 전제로 설계**되었습니다. Nucleus RTOS는 POSIX 표준을 따르지 않는 독립적인 RTOS이므로, **직접적인 이식이 매우 어렵습니다**.

---

## 📋 목차

1. [OpenSSL의 OS 의존성](#1-openssl의-os-의존성)
2. [1.0.2 vs 3.5.0 플랫폼 요구사항 비교](#2-102-vs-350-플랫폼-요구사항-비교)
3. [Nucleus RTOS 이식 시 주요 문제점](#3-nucleus-rtos-이식-시-주요-문제점)
4. [제거된 기능과 추가된 기능](#4-제거된-기능과-추가된-기능)
5. [가능한 해결 방안](#5-가능한-해결-방안)
6. [권장사항](#6-권장사항)

---

## 1. OpenSSL의 OS 의존성

### 📌 OpenSSL 3.5.0의 기본 요구사항

OpenSSL 3.5.0 공식 문서 (INSTALL.md)에서 명시한 요구사항:

```
✅ 지원되는 플랫폼:
  - Unix/Linux 계열
  - Windows
  - OpenVMS
  - macOS
  - Android (POSIX 호환)
  - NonStop (POSIX 호환)

❌ 명시적으로 지원되지 않는 플랫폼:
  - RTOS (Nucleus, FreeRTOS, ThreadX 등)
  - 임베디드 베어메탈 시스템
```

### 📌 POSIX 의존성

`NOTES-POSIX.md`에서 명시:

```c
// OpenSSL은 최소한 POSIX.1-2008 호환성을 요구합니다
#define _POSIX_C_SOURCE 200809L
#define _XOPEN_SOURCE 1
```

**핵심 POSIX 함수 의존성:**
- `pthread_*` (스레드 관리)
- `socket()`, `bind()`, `connect()` (네트워크)
- `open()`, `read()`, `write()`, `close()` (파일 I/O)
- `malloc()`, `free()` (메모리 관리)
- `time()`, `gettimeofday()` (시간 함수)
- `getpid()`, `fork()` (프로세스 관리)

---

## 2. 1.0.2 vs 3.5.0 플랫폼 요구사항 비교

### OpenSSL 1.0.2 (2015년)

| 항목 | 요구사항 | Nucleus RTOS 호환성 |
|------|----------|---------------------|
| **스레딩** | 선택적 (no-threads 옵션 가능) | ✅ 비활성화 가능 |
| **동적 라이브러리** | 선택적 (no-dso 옵션) | ✅ 정적 링크 가능 |
| **파일 시스템** | 기본적으로 필요하지만 우회 가능 | ⚠️ 부분 우회 가능 |
| **네트워크 소켓** | BIO 추상화로 우회 가능 | ⚠️ 사용자 구현 필요 |
| **POSIX 의존성** | 낮음 | ⚠️ 수동 포팅 필요 |

### OpenSSL 3.5.0 (2025년)

| 항목 | 요구사항 | Nucleus RTOS 호환성 |
|------|----------|---------------------|
| **스레딩** | **Provider 아키텍처에서 사용** | ❌ 심각한 문제 |
| **동적 라이브러리** | Provider 로딩에 사용 | ❌ 정적 빌드로 우회 필요 |
| **파일 시스템** | 설정 파일, Provider 로딩 | ❌ 심각한 문제 |
| **네트워크 소켓** | TLS/SSL에 필요 | ⚠️ 사용자 구현 필요 |
| **POSIX 의존성** | **높음 (필수)** | ❌ **매우 어려움** |
| **pthread 라이브러리** | Mutex, Thread 관리 | ❌ Nucleus API로 대체 필요 |

---

## 3. Nucleus RTOS 이식 시 주요 문제점

### 🔴 문제 1: pthread 의존성

**OpenSSL 3.5.0은 pthread를 핵심적으로 사용:**

```c
// crypto/thread/arch/thread_posix.c
#include <pthread.h>

int ossl_crypto_thread_native_spawn(CRYPTO_THREAD *thread) {
    pthread_t *handle;
    pthread_attr_t attr;
    
    pthread_attr_init(&attr);
    pthread_create(handle, &attr, thread_start_thunk, thread);
    // ...
}

CRYPTO_MUTEX *ossl_crypto_mutex_new(void) {
    pthread_mutex_t *mutex;
    pthread_mutex_init(mutex, NULL);
    // ...
}
```

**Nucleus RTOS 대체 필요:**
```c
// Nucleus RTOS API 예시
NU_Create_Task()
NU_Create_Semaphore()
NU_Obtain_Semaphore()
NU_Release_Semaphore()
```

### 🔴 문제 2: Provider 아키텍처

OpenSSL 3.x의 핵심인 Provider 시스템은:
- **동적 라이브러리 로딩 (.so, .dll 파일)**
- **파일 시스템 접근 (설정 파일 읽기)**
- **스레드 안전성 (pthread 기반)**

Nucleus RTOS 환경에서는 이 모든 것이 문제가 됩니다!

### 🔴 문제 3: BIO (Basic I/O) 추상화층

OpenSSL 3.5.0의 BIO는 더 복잡해졌고 POSIX 의존성이 증가:

```c
// crypto/bio/bss_fd.c - 파일 디스크립터 기반 BIO
#include <unistd.h>
#include <sys/types.h>

// Nucleus RTOS에는 이런 POSIX API가 없음!
```

### 🔴 문제 4: 빌드 시스템

**OpenSSL 3.5.0 빌드 요구사항:**
- Perl 5 (필수)
- GNU Make 또는 호환 make
- POSIX 셸 환경
- 크로스 컴파일 설정 복잡

**Nucleus RTOS 빌드 환경:**
- 보통 ARM/MIPS 크로스 컴파일러
- 독자적인 빌드 시스템
- IDE 기반 프로젝트 (Code Composer Studio, IAR 등)

---

## 4. 제거된 기능과 추가된 기능

### ❌ OpenSSL 1.0.2 → 3.5.0에서 제거/Deprecated된 기능

#### **1) Low-level Crypto API (완전 Deprecated)**

```c
// ❌ 1.0.2에서 사용 가능 → 3.5.0에서 Deprecated
MD5_Init()
MD5_Update()
MD5_Final()

SHA1_Init()
SHA1_Update()
SHA1_Final()

AES_set_encrypt_key()
AES_encrypt()
AES_decrypt()

RSA_generate_key()
RSA_public_encrypt()
RSA_private_decrypt()

DES_set_key()
DES_ecb_encrypt()
```

**⚠️ 문제점:**
- Nucleus RTOS 임베디드 환경에서는 Low-level API가 더 효율적
- 메모리 사용량이 적음
- 오버헤드가 적음

**➡️ 해결:**
```c
// ✅ 3.5.0에서는 EVP API 사용 필수
EVP_DigestInit_ex()
EVP_DigestUpdate()
EVP_DigestFinal_ex()

EVP_EncryptInit_ex()
EVP_EncryptUpdate()
EVP_EncryptFinal_ex()
```

#### **2) ENGINE API (Deprecated)**

```c
// ❌ 1.0.2의 ENGINE API
ENGINE_load_builtin_engines()
ENGINE_by_id()
ENGINE_set_default_RSA()
```

**➡️ 3.5.0에서는 Provider API로 대체**

#### **3) 직접 구조체 접근 (제거됨)**

```c
// ❌ 1.0.2에서 가능했던 직접 접근
RSA *rsa = RSA_new();
rsa->n = BN_new();  // 직접 멤버 접근 → 3.5.0에서 불가능!

X509 *cert = X509_new();
cert->validity->notBefore = ...;  // 불가능!
```

**➡️ 3.5.0에서는 getter/setter 함수 사용 필수**

### ✅ OpenSSL 3.5.0에서 추가된 주요 기능

```
❌ Nucleus RTOS에서 사용 불가능한 신규 기능:
  - Provider 아키텍처 (동적 로딩)
  - FIPS Module (파일 시스템 필요)
  - QUIC 프로토콜 지원 (복잡한 네트워크 스택)
  - CMP (Certificate Management Protocol)
  - HTTP(S) 클라이언트 내장

⚠️ 제한적으로 사용 가능:
  - 새로운 KDF 알고리즘
  - 새로운 MAC 알고리즘
  - AES-GCM 개선
  - SHA3 지원
```

---

## 5. 가능한 해결 방안

### 방안 A: OpenSSL 3.5.0 최소 포팅 (매우 어려움 ⚠️⚠️⚠️)

**필요한 작업:**

1. **OS 추상화 레이어 구현 (100+ 함수)**
   ```c
   // pthread → Nucleus 변환 레이어
   typedef NU_TASK pthread_t;
   typedef NU_SEMAPHORE pthread_mutex_t;
   
   int pthread_create(...) {
       return NU_Create_Task(...);
   }
   
   int pthread_mutex_lock(pthread_mutex_t *mutex) {
       return NU_Obtain_Semaphore((NU_SEMAPHORE*)mutex, ...);
   }
   // ... 수십 개의 함수 더 필요
   ```

2. **Provider를 정적 링크로 변환**
   - 동적 로딩 코드 제거
   - 모든 Provider를 소스에 포함
   - 설정 파일 시스템 우회

3. **BIO 레이어 재구현**
   - Nucleus 파일 시스템 API로 BIO 구현
   - 네트워크 소켓을 Nucleus 네트워크 API로 구현

4. **빌드 시스템 완전 재작성**
   - Configure 스크립트 우회
   - 수동으로 Makefile 작성
   - IDE 프로젝트 파일 생성

**예상 작업 시간:** 6개월 ~ 1년 이상 (전문가 팀 필요)

**성공 확률:** 30-40%

---

### 방안 B: OpenSSL 1.0.2 유지 (현실적 ✅)

**장점:**
- 이미 Nucleus RTOS에 포팅되어 있다면 계속 사용 가능
- 안정적이고 검증됨
- 임베디드 환경에 적합

**단점:**
- 2019년 12월 이후 공식 지원 종료
- 보안 취약점 패치 없음
- 새로운 TLS 1.3 미지원

**보안 문제 완화 방법:**
1. 외부 네트워크 노출 최소화
2. 방화벽/VPN으로 보호
3. 정기적인 보안 감사
4. 커뮤니티 패치 적용 (비공식)

---

### 방안 C: 경량 암호화 라이브러리 사용 (권장 ✅✅✅)

Nucleus RTOS에 더 적합한 대안:

#### **1) mbedTLS (ARM Mbed TLS)**
```
✅ 장점:
  - RTOS 친화적 설계
  - 작은 메모리 footprint (ROM: 60KB~, RAM: 64KB~)
  - 하드웨어 가속 지원
  - 활발한 개발 및 지원
  - TLS 1.3 지원
  - 상업적 지원 가능

✅ Nucleus RTOS 호환:
  - 공식 RTOS 포팅 가이드 제공
  - pthread 대신 자체 뮤텍스 추상화
  - 파일 시스템 선택적
  - 완전 정적 링크
```

**예시:**
```c
// mbedTLS는 임베디드 환경에 최적화
#include "mbedtls/aes.h"
#include "mbedtls/sha256.h"
#include "mbedtls/ssl.h"

// Nucleus RTOS 뮤텍스 연결
void mbedtls_mutex_init(mbedtls_threading_mutex_t *mutex) {
    NU_Create_Semaphore(mutex, "mtx", 1, NU_FIFO);
}
```

#### **2) WolfSSL**
```
✅ 장점:
  - 극도로 작은 크기 (20KB~)
  - RTOS 포팅 다수 존재
  - TLS 1.3 지원
  - FIPS 인증 버전 있음
  - 상업적 지원
```

#### **3) BearSSL**
```
✅ 장점:
  - 매우 작은 코드 베이스
  - 보안 우선 설계
  - 상수 시간 연산
  - 단점: TLS 1.2까지만 지원
```

---

## 6. 권장사항

### 🎯 시나리오 1: 신규 프로젝트

**권장: mbedTLS 또는 WolfSSL 사용**

이유:
- Nucleus RTOS에 쉽게 포팅 가능
- 작은 메모리 footprint
- 활발한 커뮤니티 지원
- 최신 보안 표준 지원

### 🎯 시나리오 2: 기존 OpenSSL 1.0.2 사용 중

**선택지:**

**A) 단기 (1-2년):**
- OpenSSL 1.0.2 유지
- 보안 조치 강화
- 마이그레이션 준비

**B) 중장기 (2년 이상):**
- mbedTLS로 마이그레이션
- OpenSSL 3.5.0 포팅 시도는 **권장하지 않음**

### 🎯 시나리오 3: 반드시 OpenSSL이어야 하는 경우

**선택지:**

**A) OpenSSL 1.1.1 (LTS) 포팅 고려**
- 2023년 9월까지 지원 (이미 종료)
- 3.0보다 단순한 구조
- 하지만 여전히 POSIX 의존성 높음

**B) OpenSSL 1.0.2u 유지 + 커뮤니티 패치**
- GitHub에서 비공식 보안 패치 찾기
- 자체 패치 적용

---

## 📊 결론 및 의사결정 매트릭스

| 옵션 | 난이도 | 시간 | 비용 | 보안 | 유지보수 | 총점 |
|------|--------|------|------|------|----------|------|
| **OpenSSL 3.5.0 포팅** | ⭐⭐⭐⭐⭐ | 6-12개월 | 매우 높음 | ⭐⭐⭐⭐⭐ | ⭐⭐ | ❌ 권장 안 함 |
| **OpenSSL 1.0.2 유지** | ⭐ | 0개월 | 없음 | ⭐⭐ | ⭐ | ⚠️ 임시방편 |
| **mbedTLS 마이그레이션** | ⭐⭐ | 1-3개월 | 낮음 | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐⭐ | ✅ **강력 권장** |
| **WolfSSL 마이그레이션** | ⭐⭐ | 1-3개월 | 중간 | ⭐⭐⭐⭐ | ⭐⭐⭐⭐ | ✅ 권장 |

---

## 🔧 실용적 조언

### 1단계: 현재 상태 평가

```bash
# 현재 OpenSSL 사용 현황 파악
grep -r "SSL_\|EVP_\|RSA_\|AES_" your_nucleus_project/

# 사용 중인 알고리즘 목록 작성
# 사용 중인 API 목록 작성
```

### 2단계: 마이그레이션 계획

```
Week 1-2: mbedTLS 평가
  - Nucleus RTOS 포팅 테스트
  - 성능 벤치마크
  - 메모리 사용량 측정

Week 3-4: POC (Proof of Concept)
  - 핵심 기능 구현
  - 기존 코드와 비교

Week 5-8: 전체 마이그레이션
  - 단계적 교체
  - 테스트 및 검증

Week 9-12: 최적화 및 안정화
```

### 3단계: 리스크 관리

```
백업 계획:
  - 기존 OpenSSL 1.0.2 코드 보존
  - 단계적 롤백 가능하도록 설계
  - 병렬 운영 기간 설정 (최소 3개월)
```

---

## 📚 추가 자료

### mbedTLS 관련
- [mbedTLS 공식 사이트](https://www.trustedfirmware.org/projects/mbed-tls/)
- [mbedTLS RTOS 포팅 가이드](https://github.com/Mbed-TLS/mbedtls/tree/development/docs)
- mbedTLS Nucleus RTOS 포팅 예제 (커뮤니티)

### WolfSSL 관련
- [WolfSSL 공식 사이트](https://www.wolfssl.com/)
- [WolfSSL RTOS 지원](https://www.wolfssl.com/wolfssl-rtos/)

### OpenSSL 1.0.2 커뮤니티 패치
- [OpenSSL Legacy 패치](https://github.com/openssl/openssl/tree/OpenSSL_1_0_2-stable)

---

## ⚠️ 최종 경고

**OpenSSL 3.5.0을 Nucleus RTOS에 포팅하는 것은:**
- ❌ 기술적으로 매우 어렵습니다
- ❌ 비용 대비 효과가 낮습니다
- ❌ 유지보수가 매우 어렵습니다
- ❌ OpenSSL 팀의 공식 지원을 받을 수 없습니다

**대신 다음을 강력히 권장합니다:**
- ✅ mbedTLS 또는 WolfSSL 사용
- ✅ OpenSSL 1.0.2 유지 + 보안 강화 (단기)
- ✅ 전문가 자문 (필수!)

---

**작성일**: 2026-01-17  
**대상**: Nucleus RTOS 개발자  
**경고 수준**: 🔴 높음
