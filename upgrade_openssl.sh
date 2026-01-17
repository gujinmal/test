#!/bin/bash

# OpenSSL 버전 업그레이드 자동화 스크립트
# 작성일: 2026-01-17
# OpenSSL 1.0.2 → 3.5.0 마이그레이션 도구

set -e  # 에러 발생 시 스크립트 중단

# 색상 코드
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 로깅 함수
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 배너 출력
print_banner() {
    echo -e "${GREEN}"
    echo "╔═══════════════════════════════════════════════════════════╗"
    echo "║         OpenSSL 버전 업그레이드 자동화 스크립트          ║"
    echo "║              1.0.2 → 3.5.0 마이그레이션                  ║"
    echo "╚═══════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

# 현재 OpenSSL 버전 확인
check_current_version() {
    log_info "현재 설치된 OpenSSL 버전 확인 중..."
    
    if command -v openssl &> /dev/null; then
        CURRENT_VERSION=$(openssl version)
        log_info "현재 버전: $CURRENT_VERSION"
    else
        log_warning "시스템에 OpenSSL이 설치되어 있지 않습니다."
    fi
}

# 필수 도구 확인
check_dependencies() {
    log_info "필수 도구 확인 중..."
    
    REQUIRED_TOOLS=("git" "gcc" "make" "perl")
    MISSING_TOOLS=()
    
    for tool in "${REQUIRED_TOOLS[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            MISSING_TOOLS+=("$tool")
        fi
    done
    
    if [ ${#MISSING_TOOLS[@]} -gt 0 ]; then
        log_error "다음 도구가 설치되어 있지 않습니다: ${MISSING_TOOLS[*]}"
        log_info "Ubuntu/Debian: sudo apt-get install git build-essential perl"
        log_info "CentOS/RHEL: sudo yum install git gcc make perl"
        exit 1
    fi
    
    log_success "모든 필수 도구가 설치되어 있습니다."
}

# OpenSSL 저장소 클론
clone_openssl() {
    log_info "OpenSSL GitHub 저장소 클론 중..."
    
    if [ -d "openssl" ]; then
        log_warning "openssl 디렉토리가 이미 존재합니다."
        read -p "기존 디렉토리를 삭제하고 다시 클론하시겠습니까? (y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            rm -rf openssl
        else
            log_info "기존 디렉토리를 사용합니다."
            cd openssl
            return
        fi
    fi
    
    git clone https://github.com/openssl/openssl.git
    cd openssl
    log_success "저장소 클론 완료!"
}

# OpenSSL 3.5.0으로 체크아웃
checkout_version() {
    log_info "OpenSSL 3.5.0 버전으로 전환 중..."
    
    # 사용 가능한 3.5.x 태그 표시
    log_info "사용 가능한 OpenSSL 3.5.x 버전:"
    git tag | grep "openssl-3.5" | head -10
    
    # 최신 3.5.x 버전 자동 선택
    LATEST_35=$(git tag | grep "^openssl-3.5.[0-9]*$" | sort -V | tail -1)
    log_info "최신 버전으로 체크아웃: $LATEST_35"
    
    git checkout "$LATEST_35"
    
    # 버전 확인
    if [ -f "VERSION.dat" ]; then
        log_success "버전 정보:"
        cat VERSION.dat
    fi
}

# OpenSSL 설정
configure_openssl() {
    log_info "OpenSSL 빌드 설정 중..."
    
    # 설치 경로 선택
    echo ""
    echo "설치 경로를 선택하세요:"
    echo "1) 시스템 전역 설치 (/usr/local/openssl-3.5.0) [root 권한 필요]"
    echo "2) 사용자 홈 디렉토리 ($HOME/openssl-3.5.0) [권장]"
    echo "3) 현재 디렉토리 ($(pwd)/install)"
    read -p "선택 (1/2/3): " -n 1 -r
    echo
    
    case $REPLY in
        1)
            INSTALL_PREFIX="/usr/local/openssl-3.5.0"
            log_warning "root 권한이 필요합니다. 설치 시 sudo를 사용하세요."
            ;;
        2)
            INSTALL_PREFIX="$HOME/openssl-3.5.0"
            ;;
        3)
            INSTALL_PREFIX="$(pwd)/install"
            ;;
        *)
            log_error "잘못된 선택입니다."
            exit 1
            ;;
    esac
    
    log_info "설치 경로: $INSTALL_PREFIX"
    
    # Configure 실행
    ./Configure --prefix="$INSTALL_PREFIX" --openssldir="$INSTALL_PREFIX"
    
    log_success "빌드 설정 완료!"
}

# OpenSSL 빌드
build_openssl() {
    log_info "OpenSSL 빌드 중... (10-30분 소요)"
    
    # CPU 코어 수 확인
    NPROC=$(nproc 2>/dev/null || echo 4)
    log_info "병렬 빌드 작업 수: $NPROC"
    
    make -j"$NPROC"
    
    log_success "빌드 완료!"
}

# OpenSSL 테스트
test_openssl() {
    log_info "OpenSSL 테스트 실행 여부를 선택하세요."
    read -p "테스트를 실행하시겠습니까? (y/n, 10-20분 소요): " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        log_info "테스트 실행 중..."
        make test
        log_success "테스트 완료!"
    else
        log_info "테스트를 건너뜁니다."
    fi
}

# OpenSSL 설치
install_openssl() {
    log_info "OpenSSL 설치 중..."
    
    # root 권한이 필요한지 확인
    if [[ "$INSTALL_PREFIX" == /usr/* ]]; then
        sudo make install
    else
        make install
    fi
    
    log_success "설치 완료!"
    log_info "설치 위치: $INSTALL_PREFIX"
}

# 환경변수 설정 안내
setup_environment() {
    log_info "환경변수 설정 안내"
    echo ""
    echo "다음 환경변수를 ~/.bashrc 또는 ~/.zshrc에 추가하세요:"
    echo ""
    echo -e "${GREEN}export PATH=$INSTALL_PREFIX/bin:\$PATH${NC}"
    echo -e "${GREEN}export LD_LIBRARY_PATH=$INSTALL_PREFIX/lib:\$LD_LIBRARY_PATH${NC}"
    echo -e "${GREEN}export PKG_CONFIG_PATH=$INSTALL_PREFIX/lib/pkgconfig:\$PKG_CONFIG_PATH${NC}"
    echo ""
    
    # 자동 추가 옵션
    read -p "자동으로 ~/.bashrc에 추가하시겠습니까? (y/n): " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "" >> ~/.bashrc
        echo "# OpenSSL 3.5.0 환경변수" >> ~/.bashrc
        echo "export PATH=$INSTALL_PREFIX/bin:\$PATH" >> ~/.bashrc
        echo "export LD_LIBRARY_PATH=$INSTALL_PREFIX/lib:\$LD_LIBRARY_PATH" >> ~/.bashrc
        echo "export PKG_CONFIG_PATH=$INSTALL_PREFIX/lib/pkgconfig:\$PKG_CONFIG_PATH" >> ~/.bashrc
        
        log_success "~/.bashrc에 환경변수가 추가되었습니다."
        log_info "변경사항을 적용하려면 'source ~/.bashrc'를 실행하세요."
    fi
}

# 설치 확인
verify_installation() {
    log_info "설치 확인 중..."
    
    # 환경변수 임시 적용
    export PATH="$INSTALL_PREFIX/bin:$PATH"
    export LD_LIBRARY_PATH="$INSTALL_PREFIX/lib:$LD_LIBRARY_PATH"
    
    if [ -x "$INSTALL_PREFIX/bin/openssl" ]; then
        VERSION=$("$INSTALL_PREFIX/bin/openssl" version)
        log_success "OpenSSL 설치 확인: $VERSION"
        
        echo ""
        log_info "상세 정보:"
        "$INSTALL_PREFIX/bin/openssl" version -a
        
        echo ""
        log_info "사용 가능한 Provider:"
        "$INSTALL_PREFIX/bin/openssl" list -providers
    else
        log_error "OpenSSL 실행 파일을 찾을 수 없습니다."
        exit 1
    fi
}

# 마이그레이션 가이드 표시
show_migration_guide() {
    echo ""
    log_info "다음 단계:"
    echo ""
    echo "1. 환경변수 적용:"
    echo "   source ~/.bashrc"
    echo ""
    echo "2. 마이그레이션 가이드 문서 확인:"
    echo "   cat /home/user/webapp/OPENSSL_UPGRADE_GUIDE_KR.md"
    echo "   cat /home/user/webapp/migration_examples.md"
    echo ""
    echo "3. 기존 코드 수정:"
    echo "   - Deprecated API를 EVP API로 변경"
    echo "   - 빌드 설정에서 OpenSSL 3.5.0 경로 지정"
    echo "   - 테스트 실행 및 검증"
    echo ""
    log_success "OpenSSL 3.5.0 설치가 완료되었습니다!"
}

# 메인 실행 함수
main() {
    print_banner
    
    # 단계별 실행
    check_current_version
    echo ""
    
    check_dependencies
    echo ""
    
    clone_openssl
    echo ""
    
    checkout_version
    echo ""
    
    configure_openssl
    echo ""
    
    build_openssl
    echo ""
    
    test_openssl
    echo ""
    
    install_openssl
    echo ""
    
    verify_installation
    echo ""
    
    setup_environment
    echo ""
    
    show_migration_guide
}

# 스크립트 실행
main
