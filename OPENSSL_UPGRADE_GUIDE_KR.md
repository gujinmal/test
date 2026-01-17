# 📘 OpenSSL 버전 업그레이드 완전 가이드 (1.0.2 → 3.5.0)

## 🎯 목차
1. [Git & GitHub 기본 개념](#1-git--github-기본-개념)
2. [OpenSSL 저장소 가져오기](#2-openssl-저장소-가져오기)
3. [버전 전환하기](#3-버전-전환하기)
4. [주요 변경사항 확인](#4-주요-변경사항-확인)
5. [빌드 및 설치](#5-빌드-및-설치)
6. [마이그레이션 체크리스트](#6-마이그레이션-체크리스트)

---

## 1. Git & GitHub 기본 개념

### 🔹 핵심 용어 설명

| 용어 | 설명 | 예시 |
|------|------|------|
| **Repository (리포지토리)** | 프로젝트의 모든 파일과 변경 이력이 저장된 공간 | GitHub의 openssl/openssl |
| **Clone (클론)** | 원격 저장소를 내 컴퓨터로 복사하기 | `git clone https://...` |
| **Branch (브랜치)** | 코드의 독립적인 작업 흐름 | master, openssl-3.5 |
| **Tag (태그)** | 특정 버전을 표시하는 이름표 | openssl-3.5.0 |
| **Checkout (체크아웃)** | 특정 버전/브랜치로 전환하기 | `git checkout openssl-3.5.0` |

### 🔹 Git 기본 명령어

```bash
# 저장소 복제
git clone <저장소_URL>

# 브랜치 목록 보기
git branch -a

# 태그 목록 보기
git tag

# 특정 버전으로 전환
git checkout <버전_이름>

# 현재 상태 확인
git status

# 변경 이력 보기
git log
```

---

## 2. OpenSSL 저장소 가져오기

### 📥 Step 1: GitHub에서 OpenSSL 클론하기

```bash
# 작업 디렉토리로 이동
cd /home/user/webapp

# OpenSSL 공식 저장소 클론 (5-10분 소요)
git clone https://github.com/openssl/openssl.git

# 다운로드한 디렉토리로 이동
cd openssl

# 디렉토리 구조 확인
ls -la
```

### 📂 주요 디렉토리 구조

```
openssl/
├── apps/           # OpenSSL 명령줄 도구
├── crypto/         # 암호화 알고리즘 구현
├── ssl/            # SSL/TLS 프로토콜 구현
├── include/        # 헤더 파일
├── test/           # 테스트 코드
├── doc/            # 문서
├── Configure       # 빌드 설정 스크립트
├── INSTALL.md      # 설치 가이드
└── CHANGES.md      # 변경 이력
```

---

## 3. 버전 전환하기

### 🔄 Step 2: 사용 가능한 버전 확인

```bash
# 모든 브랜치 보기
git branch -a

# OpenSSL 3.5 관련 태그 찾기
git tag | grep "openssl-3.5"
```

### ✅ 출력 예시:
```
openssl-3.5.0       ← 우리가 사용할 버전
openssl-3.5.0-alpha1
openssl-3.5.0-beta1
openssl-3.5.1
openssl-3.5.2
openssl-3.5.3
openssl-3.5.4
```

### 🎯 Step 3: OpenSSL 3.5.0으로 전환

```bash
# OpenSSL 3.5.0 버전으로 전환
git checkout openssl-3.5.0

# 버전 확인
cat VERSION.dat
```

### ✅ 확인 결과:
```
MAJOR=3
MINOR=5
PATCH=0
PRE_RELEASE_TAG=
BUILD_METADATA=
RELEASE_DATE="8 Apr 2025"
SHLIB_VERSION=3
```

---

## 4. 주요 변경사항 확인

### ⚠️ OpenSSL 1.0.2 → 3.5.0 주요 변경사항

#### 🔴 **중요! 호환성 문제**

OpenSSL 3.x는 1.0.2와 **대규모 API 변경**이 있습니다:

1. **Provider 아키텍처 도입**
   - 기존: 하드코딩된 알고리즘
   - 신규: 플러그인 방식의 Provider 시스템

2. **Deprecated API**
   - 많은 1.0.2 API가 deprecated (사용 중단)
   - 새로운 EVP API 사용 권장

3. **Low-level API 제거**
   - MD5_Init, SHA1_Init 등 직접 호출 불가
   - EVP_Digest* 함수 사용 필요

4. **Default 알고리즘 변경**
   - 더 강력한 보안 기본값 사용
   - 약한 알고리즘 기본 비활성화

### 📖 변경사항 문서 확인

```bash
# 상세 변경 이력 보기
cd /home/user/webapp/openssl
less CHANGES.md

# 마이그레이션 가이드 보기
less doc/man7/migration_guide.pod
```

---

## 5. 빌드 및 설치

### 🔨 Step 4: OpenSSL 3.5.0 빌드하기

#### **Option A: 시스템 전역 설치 (권장)**

```bash
cd /home/user/webapp/openssl

# 빌드 설정 (기본 옵션)
./Configure

# 또는 특정 경로에 설치
./Configure --prefix=/usr/local/openssl-3.5.0 --openssldir=/usr/local/openssl-3.5.0

# 빌드 (시간 소요: 10-30분)
make -j$(nproc)

# 테스트 실행 (선택사항, 시간 소요: 10-20분)
make test

# 설치 (root 권한 필요)
sudo make install
```

#### **Option B: 로컬 개발 환경용**

```bash
# 사용자 홈 디렉토리에 설치
./Configure --prefix=$HOME/openssl-3.5.0 --openssldir=$HOME/openssl-3.5.0

make -j$(nproc)
make test
make install

# 환경변수 설정 (~/.bashrc 또는 ~/.zshrc에 추가)
export PATH=$HOME/openssl-3.5.0/bin:$PATH
export LD_LIBRARY_PATH=$HOME/openssl-3.5.0/lib:$LD_LIBRARY_PATH
export PKG_CONFIG_PATH=$HOME/openssl-3.5.0/lib/pkgconfig:$PKG_CONFIG_PATH
```

### ✅ Step 5: 설치 확인

```bash
# OpenSSL 버전 확인
openssl version

# 상세 정보 확인
openssl version -a

# 사용 가능한 알고리즘 확인
openssl list -providers
```

---

## 6. 마이그레이션 체크리스트

### 📝 기존 애플리케이션 업그레이드 체크리스트

#### ✅ **1단계: 호환성 검토**

- [ ] 현재 코드에서 사용 중인 OpenSSL API 목록 작성
- [ ] Deprecated API 확인 (`grep -r "MD5_Init\|SHA1_Init\|RSA_new" 코드경로/`)
- [ ] 컴파일 경고 메시지 확인

#### ✅ **2단계: 코드 수정**

**Before (OpenSSL 1.0.2):**
```c
#include <openssl/md5.h>

// Old API (Deprecated)
MD5_CTX ctx;
MD5_Init(&ctx);
MD5_Update(&ctx, data, len);
MD5_Final(hash, &ctx);
```

**After (OpenSSL 3.5.0):**
```c
#include <openssl/evp.h>

// New EVP API (Recommended)
EVP_MD_CTX *ctx = EVP_MD_CTX_new();
EVP_DigestInit_ex(ctx, EVP_md5(), NULL);
EVP_DigestUpdate(ctx, data, len);
EVP_DigestFinal_ex(ctx, hash, &len);
EVP_MD_CTX_free(ctx);
```

#### ✅ **3단계: 빌드 설정 수정**

**CMakeLists.txt 예시:**
```cmake
# OpenSSL 3.x 찾기
find_package(OpenSSL 3.5 REQUIRED)

# 링크
target_link_libraries(your_app OpenSSL::SSL OpenSSL::Crypto)
```

**Makefile 예시:**
```makefile
# 컴파일 플래그
CFLAGS += -I/usr/local/openssl-3.5.0/include
LDFLAGS += -L/usr/local/openssl-3.5.0/lib -lssl -lcrypto
```

#### ✅ **4단계: 테스트**

- [ ] 단위 테스트 실행
- [ ] 통합 테스트 실행
- [ ] 성능 테스트 (OpenSSL 3.x는 일부 기능이 느릴 수 있음)
- [ ] 보안 테스트

---

## 🚀 빠른 시작 명령어 요약

```bash
# 1. 저장소 클론
cd /home/user/webapp
git clone https://github.com/openssl/openssl.git
cd openssl

# 2. 버전 전환
git checkout openssl-3.5.0

# 3. 빌드 및 설치
./Configure --prefix=/usr/local/openssl-3.5.0
make -j$(nproc)
make test
sudo make install

# 4. 버전 확인
/usr/local/openssl-3.5.0/bin/openssl version
```

---

## 📚 추가 자료

### 공식 문서
- [OpenSSL 3.5 Release Notes](https://www.openssl.org/news/newslog.html)
- [Migration Guide](https://github.com/openssl/openssl/blob/master/doc/man7/migration_guide.pod)
- [OpenSSL Wiki](https://wiki.openssl.org/)

### 주요 문서 파일 (openssl/ 디렉토리 내)
```bash
INSTALL.md          # 설치 가이드
CHANGES.md          # 변경 이력
README.md           # 프로젝트 소개
doc/man7/migration_guide.pod  # 마이그레이션 가이드
```

---

## ⚠️ 주의사항

1. **백업**: 기존 OpenSSL 1.0.2를 삭제하지 말고 병렬 설치를 권장합니다
2. **의존성**: 시스템의 다른 프로그램이 OpenSSL 1.0.2에 의존할 수 있습니다
3. **테스트**: 프로덕션 환경에 적용하기 전 충분한 테스트를 수행하세요
4. **성능**: OpenSSL 3.x의 Provider 아키텍처는 일부 작업에서 오버헤드가 있을 수 있습니다
5. **라이선스**: OpenSSL 3.0부터 Apache License 2.0 사용 (이전 버전과 다름)

---

## 🆘 문제 해결

### Q1: "configure: error: Cannot find OpenSSL" 에러
```bash
# pkg-config 경로 설정
export PKG_CONFIG_PATH=/usr/local/openssl-3.5.0/lib/pkgconfig:$PKG_CONFIG_PATH
```

### Q2: 실행 시 "libssl.so.3: cannot open shared object file" 에러
```bash
# 라이브러리 경로 추가
export LD_LIBRARY_PATH=/usr/local/openssl-3.5.0/lib:$LD_LIBRARY_PATH

# 또는 시스템에 등록
sudo echo "/usr/local/openssl-3.5.0/lib" > /etc/ld.so.conf.d/openssl-3.5.0.conf
sudo ldconfig
```

### Q3: 여러 버전의 OpenSSL이 충돌
```bash
# 특정 버전 명시적으로 사용
/usr/local/openssl-3.5.0/bin/openssl version

# 컴파일 시 명시적 경로 지정
gcc -I/usr/local/openssl-3.5.0/include \
    -L/usr/local/openssl-3.5.0/lib \
    -o myapp myapp.c -lssl -lcrypto
```

---

## 🎓 다음 단계

1. ✅ OpenSSL 3.5.0 설치 완료
2. 📝 기존 코드의 API 사용 현황 파악
3. 🔄 Deprecated API를 새로운 EVP API로 변경
4. 🧪 충분한 테스트 수행
5. 🚀 프로덕션 환경에 단계적 배포

---

**작성일**: 2026-01-17  
**OpenSSL 버전**: 3.5.0  
**GitHub**: https://github.com/openssl/openssl
