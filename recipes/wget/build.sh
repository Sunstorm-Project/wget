PKG_CODE="SSTwget"
VERSION="1.25.0"
URL="https://ftpmirror.gnu.org/gnu/wget/wget-1.25.0.tar.gz"
SHA256="766e48423e79359ea31e41db9e5c289675947a7fcf2efdcedb726ac9d0da3784"

build_wget() {
    banner "Building: wget ${VERSION}"
    local dest="${STAGING}/wget"
    rm -rf "$dest" "${WORK}/wget-${VERSION}"

    download "${URL}" "${SOURCES}/wget-${VERSION}.tar.gz"
    verify_sha256 "${SOURCES}/wget-${VERSION}.tar.gz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/wget-${VERSION}.tar.gz"

    # Custom build — wget's configure (like sudo) runs the basic CC test
    # with LIBS, and -lsolcompat -lnsl -lsocket break the minimal conftest
    # link.  Pass LIBS="" to configure, supply the real libraries at make time.
    local build_dir="${WORK}/wget-build"
    rm -rf "${build_dir}"
    mkdir -p "${build_dir}"
    cd "${build_dir}"

    # Load shared SST cross-compile cache — provides gl_cv_*, ac_cv_*,
    # and getaddrinfo probes so wget's gnulib-derived configure doesn't
    # retest Solaris 7 facts already captured in sst-config.cache.
    source_sst_cache

    # configure links without libsolcompat. Check that the target header
    # maps the extension name to the same exported POSIX implementation.
    printf '%s\n' '#include <spawn.h>' \
        'int main(void) { return posix_spawn_file_actions_addchdir_np((posix_spawn_file_actions_t *)0, "."); }' | \
        "${CC}" ${COMMON_CFLAGS} ${COMMON_CPPFLAGS} -Werror=implicit-function-declaration \
        -x c - -o spawn-check ${COMMON_LDFLAGS} ${COMMON_LIBS} || return 1
    rm -f spawn-check
    export ac_cv_func_posix_spawn_file_actions_addchdir_np=yes
    export gl_cv_onwards_func_posix_spawn_file_actions_addchdir_np=yes
    export gl_cv_func_posix_spawn_works=yes
    export gl_cv_func_posix_spawn_secure_exec=yes
    export gl_cv_func_posix_spawnp_secure_exec=yes

    log "  Configuring wget..."
    "${WORK}/wget-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --with-sysroot="${SYSROOT}" \
        --with-ssl=openssl \
        --with-openssl="${SYSROOT}${PREFIX}" \
        --without-metalink \
        --disable-nls \
        --disable-ipv6 \
        CC="${CC}" \
        CXX="${CXX}" \
        AR="${AR}" \
        AS="${AS}" \
        LD="${LD}" \
        RANLIB="${RANLIB}" \
        STRIP="${STRIP}" \
        NM="${NM}" \
        OPENSSL_CFLAGS="-I${SYSROOT}${PREFIX}/include" \
        OPENSSL_LIBS="-lssl -lcrypto" \
        CPPFLAGS="${COMMON_CPPFLAGS}" \
        CFLAGS="${COMMON_CFLAGS}" \
        CXXFLAGS="${COMMON_CFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LIBS="" \
        > "${LOGS}/wget-configure.log" 2>&1 \
    || {
        log "  Configure FAILED. Last 50 lines:"
        tail -50 "${LOGS}/wget-configure.log"
        return 1
    }

    log "  Building wget..."
    logged_make "${LOGS}/wget-make.log" -j"${NPROC}" \
        LIBS="${COMMON_LIBS} -lssl -lcrypto -lz -lpcre2-8"

    log "  Installing wget to staging..."
    logged_make "${LOGS}/wget-install.log" install DESTDIR="${dest}"

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/wget"
}
