# Ship every listed /etc entry in the image, empty when no package provides it,
# so that the reset to the image's content in encdata-paths leaves /etc equal
# to /usr/etc and OSTree's config-diff reports no change for it.
ROOTFS_POSTPROCESS_COMMAND:append = " encdata_paths_mountpoints"

encdata_paths_mountpoints() {
    [ -e "${IMAGE_ROOTFS}${sbindir}/encdata-paths" ] || return 0
    for entry in ${ENCDATA_PATHS}; do
        case $entry in
        /etc/*/) [ -e "${IMAGE_ROOTFS}$entry" ] || install -d -m 0755 "${IMAGE_ROOTFS}$entry" ;;
        /etc/*)
            if [ ! -e "${IMAGE_ROOTFS}$entry" ]; then
                install -d -m 0755 "$(dirname "${IMAGE_ROOTFS}$entry")"
                install -m 0600 /dev/null "${IMAGE_ROOTFS}$entry"
            fi
            ;;
        esac
    done
}
