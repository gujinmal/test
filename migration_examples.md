# 🔄 OpenSSL 1.0.2 → 3.5.0 코드 마이그레이션 실전 예제

## 📑 목차
1. [해시 함수 (MD5, SHA)](#1-해시-함수-md5-sha)
2. [대칭키 암호화 (AES, DES)](#2-대칭키-암호화-aes-des)
3. [RSA 암호화](#3-rsa-암호화)
4. [SSL/TLS 연결](#4-ssltls-연결)
5. [인증서 처리](#5-인증서-처리)

---

## 1. 해시 함수 (MD5, SHA)

### ❌ Before (OpenSSL 1.0.2 - Deprecated)

```c
#include <openssl/md5.h>
#include <openssl/sha.h>

// MD5 해시
void md5_old(const unsigned char *data, size_t len, unsigned char *hash) {
    MD5_CTX ctx;
    MD5_Init(&ctx);
    MD5_Update(&ctx, data, len);
    MD5_Final(hash, &ctx);
}

// SHA-256 해시
void sha256_old(const unsigned char *data, size_t len, unsigned char *hash) {
    SHA256_CTX ctx;
    SHA256_Init(&ctx);
    SHA256_Update(&ctx, data, len);
    SHA256_Final(hash, &ctx);
}
```

### ✅ After (OpenSSL 3.5.0 - Recommended)

```c
#include <openssl/evp.h>
#include <openssl/err.h>

// MD5 해시
int md5_new(const unsigned char *data, size_t len, unsigned char *hash) {
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    if (ctx == NULL) return 0;
    
    unsigned int hash_len;
    int result = EVP_DigestInit_ex(ctx, EVP_md5(), NULL) &&
                 EVP_DigestUpdate(ctx, data, len) &&
                 EVP_DigestFinal_ex(ctx, hash, &hash_len);
    
    EVP_MD_CTX_free(ctx);
    return result;
}

// SHA-256 해시
int sha256_new(const unsigned char *data, size_t len, unsigned char *hash) {
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    if (ctx == NULL) return 0;
    
    unsigned int hash_len;
    int result = EVP_DigestInit_ex(ctx, EVP_sha256(), NULL) &&
                 EVP_DigestUpdate(ctx, data, len) &&
                 EVP_DigestFinal_ex(ctx, hash, &hash_len);
    
    EVP_MD_CTX_free(ctx);
    return result;
}

// 편리한 래퍼 함수 (한 번에 해시 계산)
int compute_hash(const char *algorithm, 
                 const unsigned char *data, size_t len,
                 unsigned char *hash, unsigned int *hash_len) {
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    if (ctx == NULL) return 0;
    
    const EVP_MD *md = EVP_get_digestbyname(algorithm);
    if (md == NULL) {
        EVP_MD_CTX_free(ctx);
        return 0;
    }
    
    int result = EVP_DigestInit_ex(ctx, md, NULL) &&
                 EVP_DigestUpdate(ctx, data, len) &&
                 EVP_DigestFinal_ex(ctx, hash, hash_len);
    
    EVP_MD_CTX_free(ctx);
    return result;
}

// 사용 예시
void example_usage() {
    const unsigned char data[] = "Hello, OpenSSL 3.5.0!";
    unsigned char hash[EVP_MAX_MD_SIZE];
    unsigned int hash_len;
    
    // SHA-256 해시 계산
    if (compute_hash("sha256", data, strlen((char*)data), hash, &hash_len)) {
        printf("SHA-256 해시 성공: 길이 = %u\n", hash_len);
    }
    
    // SHA3-512 해시 계산 (OpenSSL 3.x 신규 지원)
    if (compute_hash("sha3-512", data, strlen((char*)data), hash, &hash_len)) {
        printf("SHA3-512 해시 성공: 길이 = %u\n", hash_len);
    }
}
```

---

## 2. 대칭키 암호화 (AES, DES)

### ❌ Before (OpenSSL 1.0.2)

```c
#include <openssl/aes.h>

// AES-256-CBC 암호화
int aes_encrypt_old(const unsigned char *plaintext, int plaintext_len,
                    const unsigned char *key, const unsigned char *iv,
                    unsigned char *ciphertext) {
    AES_KEY enc_key;
    AES_set_encrypt_key(key, 256, &enc_key);
    
    // 블록 단위로 암호화 (패딩 직접 처리 필요)
    int num_blocks = (plaintext_len + AES_BLOCK_SIZE - 1) / AES_BLOCK_SIZE;
    unsigned char iv_copy[AES_BLOCK_SIZE];
    memcpy(iv_copy, iv, AES_BLOCK_SIZE);
    
    AES_cbc_encrypt(plaintext, ciphertext, num_blocks * AES_BLOCK_SIZE,
                   &enc_key, iv_copy, AES_ENCRYPT);
    
    return num_blocks * AES_BLOCK_SIZE;
}
```

### ✅ After (OpenSSL 3.5.0)

```c
#include <openssl/evp.h>
#include <openssl/err.h>

// AES-256-CBC 암호화
int aes_encrypt_new(const unsigned char *plaintext, int plaintext_len,
                    const unsigned char *key, const unsigned char *iv,
                    unsigned char *ciphertext) {
    EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
    if (ctx == NULL) return -1;
    
    int len = 0;
    int ciphertext_len = 0;
    
    // 초기화
    if (EVP_EncryptInit_ex(ctx, EVP_aes_256_cbc(), NULL, key, iv) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    
    // 암호화 (자동 패딩)
    if (EVP_EncryptUpdate(ctx, ciphertext, &len, plaintext, plaintext_len) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    ciphertext_len = len;
    
    // 최종 블록 (패딩 포함)
    if (EVP_EncryptFinal_ex(ctx, ciphertext + len, &len) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    ciphertext_len += len;
    
    EVP_CIPHER_CTX_free(ctx);
    return ciphertext_len;
}

// AES-256-CBC 복호화
int aes_decrypt_new(const unsigned char *ciphertext, int ciphertext_len,
                    const unsigned char *key, const unsigned char *iv,
                    unsigned char *plaintext) {
    EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
    if (ctx == NULL) return -1;
    
    int len = 0;
    int plaintext_len = 0;
    
    // 초기화
    if (EVP_DecryptInit_ex(ctx, EVP_aes_256_cbc(), NULL, key, iv) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    
    // 복호화
    if (EVP_DecryptUpdate(ctx, plaintext, &len, ciphertext, ciphertext_len) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    plaintext_len = len;
    
    // 최종 블록 (패딩 제거)
    if (EVP_DecryptFinal_ex(ctx, plaintext + len, &len) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    plaintext_len += len;
    
    EVP_CIPHER_CTX_free(ctx);
    return plaintext_len;
}

// AES-256-GCM 암호화 (인증 태그 포함)
int aes_gcm_encrypt(const unsigned char *plaintext, int plaintext_len,
                    const unsigned char *aad, int aad_len,
                    const unsigned char *key, const unsigned char *iv, int iv_len,
                    unsigned char *ciphertext, unsigned char *tag) {
    EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
    if (ctx == NULL) return -1;
    
    int len = 0;
    int ciphertext_len = 0;
    
    // GCM 모드 초기화
    if (EVP_EncryptInit_ex(ctx, EVP_aes_256_gcm(), NULL, NULL, NULL) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    
    // IV 길이 설정
    if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_SET_IVLEN, iv_len, NULL) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    
    // 키와 IV 설정
    if (EVP_EncryptInit_ex(ctx, NULL, NULL, key, iv) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    
    // AAD (Additional Authenticated Data) 제공
    if (aad != NULL && aad_len > 0) {
        if (EVP_EncryptUpdate(ctx, NULL, &len, aad, aad_len) != 1) {
            EVP_CIPHER_CTX_free(ctx);
            return -1;
        }
    }
    
    // 평문 암호화
    if (EVP_EncryptUpdate(ctx, ciphertext, &len, plaintext, plaintext_len) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    ciphertext_len = len;
    
    // 최종화
    if (EVP_EncryptFinal_ex(ctx, ciphertext + len, &len) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    ciphertext_len += len;
    
    // 인증 태그 가져오기
    if (EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_GCM_GET_TAG, 16, tag) != 1) {
        EVP_CIPHER_CTX_free(ctx);
        return -1;
    }
    
    EVP_CIPHER_CTX_free(ctx);
    return ciphertext_len;
}
```

---

## 3. RSA 암호화

### ❌ Before (OpenSSL 1.0.2)

```c
#include <openssl/rsa.h>
#include <openssl/pem.h>

// RSA 키 생성
RSA* rsa_generate_key_old(int bits) {
    RSA *rsa = RSA_generate_key(bits, RSA_F4, NULL, NULL);
    return rsa;
}

// RSA 공개키 암호화
int rsa_public_encrypt_old(unsigned char *data, int data_len,
                           unsigned char *encrypted, RSA *rsa) {
    int result = RSA_public_encrypt(data_len, data, encrypted,
                                    rsa, RSA_PKCS1_OAEP_PADDING);
    return result;
}
```

### ✅ After (OpenSSL 3.5.0)

```c
#include <openssl/evp.h>
#include <openssl/rsa.h>
#include <openssl/pem.h>
#include <openssl/encoder.h>
#include <openssl/decoder.h>

// RSA 키 생성
EVP_PKEY* rsa_generate_key_new(int bits) {
    EVP_PKEY_CTX *ctx = EVP_PKEY_CTX_new_id(EVP_PKEY_RSA, NULL);
    if (ctx == NULL) return NULL;
    
    EVP_PKEY *pkey = NULL;
    
    if (EVP_PKEY_keygen_init(ctx) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return NULL;
    }
    
    if (EVP_PKEY_CTX_set_rsa_keygen_bits(ctx, bits) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return NULL;
    }
    
    if (EVP_PKEY_keygen(ctx, &pkey) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return NULL;
    }
    
    EVP_PKEY_CTX_free(ctx);
    return pkey;
}

// RSA 공개키 암호화
int rsa_public_encrypt_new(const unsigned char *data, size_t data_len,
                           unsigned char **encrypted, size_t *encrypted_len,
                           EVP_PKEY *pkey) {
    EVP_PKEY_CTX *ctx = EVP_PKEY_CTX_new(pkey, NULL);
    if (ctx == NULL) return 0;
    
    if (EVP_PKEY_encrypt_init(ctx) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    // OAEP 패딩 설정
    if (EVP_PKEY_CTX_set_rsa_padding(ctx, RSA_PKCS1_OAEP_PADDING) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    // 필요한 버퍼 크기 계산
    if (EVP_PKEY_encrypt(ctx, NULL, encrypted_len, data, data_len) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    // 메모리 할당
    *encrypted = OPENSSL_malloc(*encrypted_len);
    if (*encrypted == NULL) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    // 실제 암호화
    if (EVP_PKEY_encrypt(ctx, *encrypted, encrypted_len, data, data_len) <= 0) {
        OPENSSL_free(*encrypted);
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    EVP_PKEY_CTX_free(ctx);
    return 1;
}

// RSA 개인키 복호화
int rsa_private_decrypt_new(const unsigned char *encrypted, size_t encrypted_len,
                            unsigned char **decrypted, size_t *decrypted_len,
                            EVP_PKEY *pkey) {
    EVP_PKEY_CTX *ctx = EVP_PKEY_CTX_new(pkey, NULL);
    if (ctx == NULL) return 0;
    
    if (EVP_PKEY_decrypt_init(ctx) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    if (EVP_PKEY_CTX_set_rsa_padding(ctx, RSA_PKCS1_OAEP_PADDING) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    // 필요한 버퍼 크기 계산
    if (EVP_PKEY_decrypt(ctx, NULL, decrypted_len, encrypted, encrypted_len) <= 0) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    *decrypted = OPENSSL_malloc(*decrypted_len);
    if (*decrypted == NULL) {
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    // 실제 복호화
    if (EVP_PKEY_decrypt(ctx, *decrypted, decrypted_len, encrypted, encrypted_len) <= 0) {
        OPENSSL_free(*decrypted);
        EVP_PKEY_CTX_free(ctx);
        return 0;
    }
    
    EVP_PKEY_CTX_free(ctx);
    return 1;
}

// RSA 키를 PEM 파일로 저장
int save_rsa_key_to_file(EVP_PKEY *pkey, const char *filename, int is_private) {
    BIO *bio = BIO_new_file(filename, "w");
    if (bio == NULL) return 0;
    
    int result;
    if (is_private) {
        result = PEM_write_bio_PrivateKey(bio, pkey, NULL, NULL, 0, NULL, NULL);
    } else {
        result = PEM_write_bio_PUBKEY(bio, pkey);
    }
    
    BIO_free(bio);
    return result;
}

// PEM 파일에서 RSA 키 로드
EVP_PKEY* load_rsa_key_from_file(const char *filename, int is_private) {
    BIO *bio = BIO_new_file(filename, "r");
    if (bio == NULL) return NULL;
    
    EVP_PKEY *pkey = NULL;
    if (is_private) {
        pkey = PEM_read_bio_PrivateKey(bio, NULL, NULL, NULL);
    } else {
        pkey = PEM_read_bio_PUBKEY(bio, NULL, NULL, NULL);
    }
    
    BIO_free(bio);
    return pkey;
}
```

---

## 4. SSL/TLS 연결

### ❌ Before (OpenSSL 1.0.2)

```c
#include <openssl/ssl.h>
#include <openssl/err.h>

// SSL 클라이언트 초기화
SSL_CTX* create_client_context_old() {
    SSL_library_init();
    SSL_load_error_strings();
    OpenSSL_add_all_algorithms();
    
    const SSL_METHOD *method = SSLv23_client_method();
    SSL_CTX *ctx = SSL_CTX_new(method);
    
    return ctx;
}
```

### ✅ After (OpenSSL 3.5.0)

```c
#include <openssl/ssl.h>
#include <openssl/err.h>

// SSL 클라이언트 초기화 (OpenSSL 3.x는 자동 초기화)
SSL_CTX* create_client_context_new() {
    // TLS 클라이언트 메소드 (자동으로 최신 TLS 버전 협상)
    const SSL_METHOD *method = TLS_client_method();
    SSL_CTX *ctx = SSL_CTX_new(method);
    
    if (ctx == NULL) {
        ERR_print_errors_fp(stderr);
        return NULL;
    }
    
    // 최소 TLS 버전 설정 (TLS 1.2 이상)
    SSL_CTX_set_min_proto_version(ctx, TLS1_2_VERSION);
    
    // 강력한 암호화 스위트만 사용
    SSL_CTX_set_cipher_list(ctx, "HIGH:!aNULL:!MD5:!RC4");
    
    // 인증서 검증 설정
    SSL_CTX_set_verify(ctx, SSL_VERIFY_PEER, NULL);
    
    // 시스템 기본 CA 인증서 로드
    SSL_CTX_set_default_verify_paths(ctx);
    
    return ctx;
}

// SSL 서버 초기화
SSL_CTX* create_server_context_new(const char *cert_file, const char *key_file) {
    const SSL_METHOD *method = TLS_server_method();
    SSL_CTX *ctx = SSL_CTX_new(method);
    
    if (ctx == NULL) {
        ERR_print_errors_fp(stderr);
        return NULL;
    }
    
    // 최소 TLS 버전 설정
    SSL_CTX_set_min_proto_version(ctx, TLS1_2_VERSION);
    
    // 인증서 로드
    if (SSL_CTX_use_certificate_file(ctx, cert_file, SSL_FILETYPE_PEM) <= 0) {
        ERR_print_errors_fp(stderr);
        SSL_CTX_free(ctx);
        return NULL;
    }
    
    // 개인키 로드
    if (SSL_CTX_use_PrivateKey_file(ctx, key_file, SSL_FILETYPE_PEM) <= 0) {
        ERR_print_errors_fp(stderr);
        SSL_CTX_free(ctx);
        return NULL;
    }
    
    // 개인키와 인증서 일치 확인
    if (!SSL_CTX_check_private_key(ctx)) {
        fprintf(stderr, "Private key does not match certificate\n");
        SSL_CTX_free(ctx);
        return NULL;
    }
    
    return ctx;
}

// HTTPS 요청 예시
int https_request_example(const char *hostname, const char *port, const char *path) {
    SSL_CTX *ctx = create_client_context_new();
    if (ctx == NULL) return -1;
    
    // 소켓 생성 및 연결 (생략: 표준 socket API 사용)
    int sock = /* ... socket creation and connection ... */ 0;
    
    // SSL 객체 생성
    SSL *ssl = SSL_new(ctx);
    SSL_set_fd(ssl, sock);
    
    // SNI (Server Name Indication) 설정
    SSL_set_tlsext_host_name(ssl, hostname);
    
    // SSL 핸드셰이크
    if (SSL_connect(ssl) <= 0) {
        ERR_print_errors_fp(stderr);
        SSL_free(ssl);
        SSL_CTX_free(ctx);
        return -1;
    }
    
    // 인증서 검증
    if (SSL_get_verify_result(ssl) != X509_V_OK) {
        fprintf(stderr, "Certificate verification failed\n");
        SSL_free(ssl);
        SSL_CTX_free(ctx);
        return -1;
    }
    
    // HTTP 요청 전송
    char request[1024];
    snprintf(request, sizeof(request),
             "GET %s HTTP/1.1\r\n"
             "Host: %s\r\n"
             "Connection: close\r\n"
             "\r\n", path, hostname);
    
    SSL_write(ssl, request, strlen(request));
    
    // 응답 수신
    char buffer[4096];
    int bytes;
    while ((bytes = SSL_read(ssl, buffer, sizeof(buffer) - 1)) > 0) {
        buffer[bytes] = '\0';
        printf("%s", buffer);
    }
    
    // 정리
    SSL_shutdown(ssl);
    SSL_free(ssl);
    SSL_CTX_free(ctx);
    
    return 0;
}
```

---

## 5. 인증서 처리

### ✅ OpenSSL 3.5.0 인증서 작업

```c
#include <openssl/x509.h>
#include <openssl/x509v3.h>
#include <openssl/pem.h>

// 자체 서명 인증서 생성
X509* generate_self_signed_cert(EVP_PKEY *pkey, const char *common_name, int days) {
    X509 *x509 = X509_new();
    if (x509 == NULL) return NULL;
    
    // 버전 설정 (X509 v3)
    X509_set_version(x509, 2);
    
    // 시리얼 번호 설정
    ASN1_INTEGER_set(X509_get_serialNumber(x509), 1);
    
    // 유효 기간 설정
    X509_gmtime_adj(X509_get_notBefore(x509), 0);
    X509_gmtime_adj(X509_get_notAfter(x509), (long)60 * 60 * 24 * days);
    
    // 공개키 설정
    X509_set_pubkey(x509, pkey);
    
    // Subject 이름 설정
    X509_NAME *name = X509_get_subject_name(x509);
    X509_NAME_add_entry_by_txt(name, "C",  MBSTRING_ASC,
                               (unsigned char *)"KR", -1, -1, 0);
    X509_NAME_add_entry_by_txt(name, "O",  MBSTRING_ASC,
                               (unsigned char *)"My Organization", -1, -1, 0);
    X509_NAME_add_entry_by_txt(name, "CN", MBSTRING_ASC,
                               (unsigned char *)common_name, -1, -1, 0);
    
    // Issuer를 Subject와 동일하게 설정 (자체 서명)
    X509_set_issuer_name(x509, name);
    
    // 인증서에 서명
    if (!X509_sign(x509, pkey, EVP_sha256())) {
        X509_free(x509);
        return NULL;
    }
    
    return x509;
}

// 인증서 정보 출력
void print_certificate_info(X509 *cert) {
    printf("Certificate Information:\n");
    
    // Subject
    char *subject = X509_NAME_oneline(X509_get_subject_name(cert), NULL, 0);
    printf("  Subject: %s\n", subject);
    OPENSSL_free(subject);
    
    // Issuer
    char *issuer = X509_NAME_oneline(X509_get_issuer_name(cert), NULL, 0);
    printf("  Issuer: %s\n", issuer);
    OPENSSL_free(issuer);
    
    // 유효 기간
    printf("  Valid from: ");
    ASN1_TIME_print(BIO_new_fp(stdout, BIO_NOCLOSE), X509_get_notBefore(cert));
    printf("\n  Valid to: ");
    ASN1_TIME_print(BIO_new_fp(stdout, BIO_NOCLOSE), X509_get_notAfter(cert));
    printf("\n");
    
    // 시리얼 번호
    ASN1_INTEGER *serial = X509_get_serialNumber(cert);
    BIGNUM *bn = ASN1_INTEGER_to_BN(serial, NULL);
    char *serial_str = BN_bn2hex(bn);
    printf("  Serial: %s\n", serial_str);
    OPENSSL_free(serial_str);
    BN_free(bn);
}

// 인증서 검증
int verify_certificate(X509 *cert, X509 *ca_cert) {
    X509_STORE *store = X509_STORE_new();
    if (store == NULL) return 0;
    
    // CA 인증서를 store에 추가
    X509_STORE_add_cert(store, ca_cert);
    
    // 검증 컨텍스트 생성
    X509_STORE_CTX *ctx = X509_STORE_CTX_new();
    if (ctx == NULL) {
        X509_STORE_free(store);
        return 0;
    }
    
    // 검증 초기화
    X509_STORE_CTX_init(ctx, store, cert, NULL);
    
    // 검증 수행
    int result = X509_verify_cert(ctx);
    
    if (result != 1) {
        int error = X509_STORE_CTX_get_error(ctx);
        printf("Certificate verification failed: %s\n",
               X509_verify_cert_error_string(error));
    }
    
    X509_STORE_CTX_free(ctx);
    X509_STORE_free(store);
    
    return result;
}

// 인증서를 PEM 파일로 저장
int save_certificate(X509 *cert, const char *filename) {
    BIO *bio = BIO_new_file(filename, "w");
    if (bio == NULL) return 0;
    
    int result = PEM_write_bio_X509(bio, cert);
    BIO_free(bio);
    
    return result;
}

// PEM 파일에서 인증서 로드
X509* load_certificate(const char *filename) {
    BIO *bio = BIO_new_file(filename, "r");
    if (bio == NULL) return NULL;
    
    X509 *cert = PEM_read_bio_X509(bio, NULL, NULL, NULL);
    BIO_free(bio);
    
    return cert;
}
```

---

## 🔧 빌드 예시

### CMakeLists.txt

```cmake
cmake_minimum_required(VERSION 3.10)
project(OpenSSL3Example C)

set(CMAKE_C_STANDARD 11)

# OpenSSL 3.5 찾기
find_package(OpenSSL 3.5 REQUIRED)

# 실행 파일 생성
add_executable(hash_example hash_example.c)
add_executable(aes_example aes_example.c)
add_executable(rsa_example rsa_example.c)
add_executable(ssl_example ssl_example.c)

# OpenSSL 링크
target_link_libraries(hash_example OpenSSL::SSL OpenSSL::Crypto)
target_link_libraries(aes_example OpenSSL::SSL OpenSSL::Crypto)
target_link_libraries(rsa_example OpenSSL::SSL OpenSSL::Crypto)
target_link_libraries(ssl_example OpenSSL::SSL OpenSSL::Crypto)

# 컴파일 옵션
target_compile_options(hash_example PRIVATE -Wall -Wextra)
target_compile_options(aes_example PRIVATE -Wall -Wextra)
target_compile_options(rsa_example PRIVATE -Wall -Wextra)
target_compile_options(ssl_example PRIVATE -Wall -Wextra)
```

### Makefile

```makefile
CC = gcc
CFLAGS = -Wall -Wextra -std=c11 -I/usr/local/openssl-3.5.0/include
LDFLAGS = -L/usr/local/openssl-3.5.0/lib -lssl -lcrypto

TARGETS = hash_example aes_example rsa_example ssl_example

all: $(TARGETS)

hash_example: hash_example.c
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)

aes_example: aes_example.c
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)

rsa_example: rsa_example.c
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)

ssl_example: ssl_example.c
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)

clean:
	rm -f $(TARGETS)

.PHONY: all clean
```

---

## 📚 추가 리소스

- [OpenSSL 3.0 Wiki - Migration Guide](https://wiki.openssl.org/index.php/OpenSSL_3.0#Migration_guide)
- [OpenSSL Documentation](https://www.openssl.org/docs/)
- [GitHub - OpenSSL Examples](https://github.com/openssl/openssl/tree/master/demos)

---

**마지막 업데이트**: 2026-01-17  
**OpenSSL 버전**: 3.5.0
