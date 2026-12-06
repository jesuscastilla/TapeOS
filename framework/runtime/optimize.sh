#!/system/bin/sh
# TapeOS System, Graphics, Desktop UI, Play Store, and Hardware Polish Service
sleep 3

EDITION=$(getprop ro.tapeos.edition)
USERS="0"
if pm list users 2>/dev/null | grep -q 'UserInfo{10:'; then
    USERS="0 10"
fi

# 1. CPU, USB & Dedicated GPU performance (including Maxwell/Pascal nouveau 3D pstate boost)
for g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    echo performance > "$g" 2>/dev/null
done
for g in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
    echo performance > "$g" 2>/dev/null
done
for d in /sys/bus/usb/devices/*/power/control; do
    echo on > "$d" 2>/dev/null
done

mkdir -p /sys/kernel/debug 2>/dev/null
mountpoint -q /sys/kernel/debug 2>/dev/null || mount -t debugfs debugfs /sys/kernel/debug 2>/dev/null
for _ps in /sys/kernel/debug/dri/*/pstate; do
    [ -w "$_ps" ] || continue
    _hi=$(awk '/^[0-9a-f][0-9a-f]:/ { sub(/:/, "", $1); last=$1 } END { print last }' "$_ps" 2>/dev/null)
    [ -n "$_hi" ] && echo "$_hi" > "$_ps" 2>/dev/null
done

# Fix cpusets for actual CPU thread count (prevents EINVAL on 4-core/6-core CPUs)
NUM_CPUS=$(nproc 2>/dev/null || echo 4)
VALID_CPUS="0-$((NUM_CPUS - 1))"
for cs in /dev/cpuset/*/cpus /dev/cpuset/cpus; do
    [ -w "$cs" ] && echo "$VALID_CPUS" > "$cs" 2>/dev/null
done
setprop vendor.sys_tuner.disable_cpuset_config true 2>/dev/null
stop touchpad-inhibitor 2>/dev/null
setprop log.tag.drmhwc WARN 2>/dev/null
setprop persist.log.tag.drmhwc WARN 2>/dev/null

# 2. Neutral TapeOS device identity & first-boot locale persistence marker
mkdir -p /data/misc 2>/dev/null
touch /data/misc/tapeos_locale_init 2>/dev/null
settings put global device_name "TapeOS" 2>/dev/null
setprop net.hostname TapeOS 2>/dev/null
for _u in $USERS; do
    settings put --user "$_u" secure bluetooth_name "TapeOS" 2>/dev/null
done

# 3. Force 3-button navigation, disable auto-rotation, and apply TapeOS dark emerald theme
cmd overlay enable com.android.internal.systemui.navbar.threebutton 2>/dev/null || true
cmd overlay disable com.android.internal.systemui.navbar.gestural 2>/dev/null || true
for _u in $USERS; do
    cmd overlay enable --user "$_u" es.diplotech.tapeos.overlay.theme.framework 2>/dev/null || true
    cmd overlay enable --user "$_u" es.diplotech.tapeos.overlay.theme.systemui 2>/dev/null || true
    cmd overlay enable --user "$_u" com.android.internal.systemui.navbar.threebutton 2>/dev/null || true
    cmd overlay disable --user "$_u" com.android.internal.systemui.navbar.gestural 2>/dev/null || true
    settings put --user "$_u" secure navigation_mode 0 2>/dev/null || true
    settings put --user "$_u" system accelerometer_rotation 0 2>/dev/null || true
    settings put --user "$_u" system user_rotation 0 2>/dev/null || true

    # Strip auto-rotate tile if previously persisted in sysui_qs_tiles
    _tiles=$(settings get --user "$_u" secure sysui_qs_tiles 2>/dev/null)
    case "$_tiles" in
        *rotation*)
            _clean_tiles=$(echo "$_tiles" | sed -e 's/,rotation//g' -e 's/rotation,//g' -e 's/^rotation$//')
            settings put --user "$_u" secure sysui_qs_tiles "$_clean_tiles" 2>/dev/null || true
            ;;
    esac
done

if [ "$(getprop persist.tapeos.theme_init)" != 1 ]; then
    cmd uimode night yes 2>/dev/null || true
    for _u in $USERS; do
        settings put --user "$_u" secure ui_night_mode 2 2>/dev/null || true
    done
    setprop persist.tapeos.theme_init 1 2>/dev/null || true
fi

# 4. Desktop PC No-Battery & Monitor Brightness UI polish
if [ "$(getprop ro.tapeos.no_battery)" = 1 ]; then
    touch /data/misc/tapeos_diag_nobat_v1 2>/dev/null
    dumpsys battery set ac 1 2>/dev/null || true
    dumpsys battery set level 100 2>/dev/null || true
    for _u in $USERS; do
        _cur_bl=$(settings get --user "$_u" secure icon_blacklist 2>/dev/null)
        case "$_cur_bl" in
            null|'') settings put --user "$_u" secure icon_blacklist battery 2>/dev/null ;;
            *battery*) ;;
            *) settings put --user "$_u" secure icon_blacklist "${_cur_bl},battery" 2>/dev/null ;;
        esac
        settings put --user "$_u" system status_bar_show_battery_percent 0 2>/dev/null || true
        for _nb_pkg in \
            es.diplotech.tapeos.overlay.nobattery.framework \
            es.diplotech.tapeos.overlay.nobattery.settings \
            es.diplotech.tapeos.overlay.nobattery.systemui \
            es.diplotech.tapeos.overlay.nobattery.diagnostics; do
            cmd overlay enable --user "$_u" "$_nb_pkg" 2>/dev/null || true
        done
    done
    # Ensure desktop rear Line Out switch event nodes stay inaccessible to WiredAccessoryManager
    for _ev in /sys/class/input/event*; do
        [ -r "$_ev/device/name" ] || continue
        case "$(cat "$_ev/device/name" 2>/dev/null)" in
            *"Line Out"*|*"line out"*) chmod 0000 "/dev/input/${_ev##*/}" 2>/dev/null || true ;;
        esac
    done
fi

if [ "$(getprop ro.tapeos.hide_brightness)" = 1 ]; then
    touch /data/misc/tapeos_titan_nobright_v1 2>/dev/null
    for _u in $USERS; do
        cmd overlay enable --user "$_u" es.diplotech.tapeos.overlay.nobrightness.systemui 2>/dev/null || true
        settings put --user "$_u" secure qs_show_brightness 0 2>/dev/null || true
        settings put --user "$_u" secure qs_show_brightness_slider 0 2>/dev/null || true
        settings put --user "$_u" system qs_show_brightness_slider 0 2>/dev/null || true
    done
fi

# 5. Window blurs & snappy desktop animation scales (0.5x on HW GPU, 0x on SW fallback)
if [ "$(getprop ro.tapeos.software_rendering)" = 1 ] || [ "$(getprop ro.hardware.egl)" = "swiftshader" ]; then
    settings put global disable_window_blurs 1 2>/dev/null
    cmd window disable-blur 1 2>/dev/null
    setprop persist.sys.sf.disable_blurs 1 2>/dev/null
    settings put global window_animation_scale 0 2>/dev/null
    settings put global transition_animation_scale 0 2>/dev/null
    settings put global animator_duration_scale 0 2>/dev/null
elif [ "$(getprop ro.surface_flinger.supports_background_blur)" = 0 ]; then
    settings put global disable_window_blurs 1 2>/dev/null
    cmd window disable-blur 1 2>/dev/null
    setprop persist.sys.sf.disable_blurs 1 2>/dev/null
    if [ "$(getprop persist.tapeos.anim_restored)" != 2 ]; then
        settings put global window_animation_scale 0.5 2>/dev/null
        settings put global transition_animation_scale 0.5 2>/dev/null
        settings put global animator_duration_scale 0.5 2>/dev/null
        setprop persist.tapeos.anim_restored 2 2>/dev/null
    fi
elif [ "$(getprop persist.tapeos.anim_restored)" != 2 ]; then
    settings put global disable_window_blurs 0 2>/dev/null
    cmd window disable-blur 0 2>/dev/null
    setprop persist.sys.sf.disable_blurs 0 2>/dev/null
    settings put global window_animation_scale 0.5 2>/dev/null
    settings put global transition_animation_scale 0.5 2>/dev/null
    settings put global animator_duration_scale 0.5 2>/dev/null
    setprop persist.tapeos.anim_restored 2 2>/dev/null
fi

# 6. Protect USB/NVMe storage from excessive swap wear & eliminate periodic sync stalls
swapoff -a 2>/dev/null
[ -e /sys/block/zram0/reset ] && echo 1 > /sys/block/zram0/reset 2>/dev/null
rm -rf /data/per_boot/zram_swap /data/vendor/swap 2>/dev/null
sysctl -w vm.swappiness=0 2>/dev/null
sysctl -w vm.dirty_background_ratio=5 2>/dev/null
sysctl -w vm.dirty_ratio=10 2>/dev/null
sysctl -w vm.dirty_writeback_centisecs=1500 2>/dev/null
sysctl -w vm.vfs_cache_pressure=100 2>/dev/null

# 7. Google Play Store DF-DFERH-01 fix & User 0/10 package hygiene (TapeOS Full)
settings put global auto_time 1 2>/dev/null
settings put global auto_time_zone 1 2>/dev/null
cmd network_time_update_service force_refresh >/dev/null 2>&1 || true

if [ "$EDITION" != "free" ] && pm path com.android.vending >/dev/null 2>&1; then
    for _u in $USERS; do
        pm enable --user "$_u" com.google.android.gsf >/dev/null 2>&1 || true
        pm enable --user "$_u" com.google.android.gms >/dev/null 2>&1 || true
        pm enable --user "$_u" com.android.vending >/dev/null 2>&1 || true
        pm enable --user "$_u" com.android.chrome >/dev/null 2>&1 || true
    done
    if [ "$(getprop persist.tapeos.play_fix_v2)" != 1 ]; then
        rm -rf /data/data/com.android.vending/cache/* /data/data/com.android.vending/code_cache/* \
               /data/user/10/com.android.vending/cache/* /data/user/10/com.android.vending/code_cache/* 2>/dev/null || true
        setprop persist.tapeos.play_fix_v2 1 2>/dev/null || true
    fi
    am broadcast -a android.server.checkin.CHECKIN >/dev/null 2>&1 || true
    am broadcast -p com.google.android.gms -a android.server.checkin.CHECKIN >/dev/null 2>&1 || true

    if echo "$USERS" | grep -qw 10; then
        for pkg in \
            com.google.android.apps.messaging \
            com.google.android.apps.photos \
            com.google.android.youtube \
            com.google.android.keep \
            com.google.android.apps.recorder \
            com.google.android.apps.bard \
            com.google.android.retaildemo \
            com.google.android.federatedcompute \
            com.google.android.ondevicepersonalization.services \
            com.google.android.aicore \
            com.google.android.marvin.talkback; do
            am force-stop --user 0 "$pkg" 2>/dev/null
            pm disable-user --user 0 "$pkg" 2>/dev/null
        done
    fi

    for pkg in \
        com.google.android.retaildemo \
        com.google.android.federatedcompute \
        com.google.android.ondevicepersonalization.services \
        com.google.android.snapshotservice \
        com.android.simappdialog \
        com.android.emergency \
        com.android.eyedropper; do
        am force-stop "$pkg" 2>/dev/null
        for _u in $USERS; do
            pm disable-user --user "$_u" "$pkg" 2>/dev/null
        done
    done
fi

# 8. Desktop multitasking tuning
setprop persist.sys.max_cached_processes 64 2>/dev/null
setprop ro.sys.fw.bg_apps_limit 64 2>/dev/null
setprop sys.use_fifo_ui 1 2>/dev/null
sync

