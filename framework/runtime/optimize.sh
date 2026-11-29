#!/system/bin/sh
# TapeOS System, Graphics, Desktop UI, and RAM Optimization Service
sleep 4

# 1. CPU & USB responsiveness
for g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    echo performance > "$g" 2>/dev/null
done
for g in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
    echo performance > "$g" 2>/dev/null
done
for d in /sys/bus/usb/devices/*/power/control; do
    echo on > "$d" 2>/dev/null
done

# Fix cpusets for actual CPU thread count (prevents EINVAL on 4-core/6-core CPUs)
NUM_CPUS=$(nproc 2>/dev/null || echo 4)
VALID_CPUS="0-$((NUM_CPUS - 1))"
for cs in /dev/cpuset/*/cpus /dev/cpuset/cpus; do
    echo "$VALID_CPUS" > "$cs" 2>/dev/null
done
setprop vendor.sys_tuner.disable_cpuset_config true
stop touchpad-inhibitor 2>/dev/null
setprop log.tag.drmhwc WARN
setprop persist.log.tag.drmhwc WARN

# 2. Desktop PC No-Battery UI (hides status-bar battery icon & enables RRO overlays)
if [ "$(getprop ro.tapeos.no_battery)" = 1 ]; then
    for _u in 0 10; do
        _cur_bl=$(settings get --user "$_u" secure icon_blacklist 2>/dev/null)
        case "$_cur_bl" in
            null|'') settings put --user "$_u" secure icon_blacklist battery 2>/dev/null ;;
            *battery*) ;;
            *) settings put --user "$_u" secure icon_blacklist "${_cur_bl},battery" 2>/dev/null ;;
        esac
        settings put --user "$_u" system status_bar_show_battery_percent 0 2>/dev/null || true
    done
    cmd overlay enable --user 0 es.diplotech.tapeos.overlay.nobattery.framework 2>/dev/null || true
    cmd overlay enable --user 10 es.diplotech.tapeos.overlay.nobattery.framework 2>/dev/null || true
    cmd overlay enable --user 0 es.diplotech.tapeos.overlay.nobattery.settings 2>/dev/null || true
    cmd overlay enable --user 10 es.diplotech.tapeos.overlay.nobattery.settings 2>/dev/null || true
    cmd overlay enable --user 0 es.diplotech.tapeos.overlay.nobattery.systemui 2>/dev/null || true
    cmd overlay enable --user 10 es.diplotech.tapeos.overlay.nobattery.systemui 2>/dev/null || true
fi

# 3. Window blurs & animations (tuned per GPU backend: Intel ANV vs NVIDIA NVK / AMD RADV vs SwiftShader)
if [ "$(getprop ro.tapeos.software_rendering)" = 1 ]; then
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
    settings put global window_animation_scale 1 2>/dev/null
    settings put global transition_animation_scale 1 2>/dev/null
    settings put global animator_duration_scale 1 2>/dev/null
elif [ "$(getprop persist.tapeos.anim_restored)" != 1 ]; then
    settings put global disable_window_blurs 0 2>/dev/null
    cmd window disable-blur 0 2>/dev/null
    setprop persist.sys.sf.disable_blurs 0 2>/dev/null
    settings put global window_animation_scale 1 2>/dev/null
    settings put global transition_animation_scale 1 2>/dev/null
    settings put global animator_duration_scale 1 2>/dev/null
    setprop persist.tapeos.anim_restored 1 2>/dev/null
fi

# 4. Protect USB/NVMe storage from excessive swap wear
swapoff -a 2>/dev/null
[ -e /sys/block/zram0/reset ] && echo 1 > /sys/block/zram0/reset 2>/dev/null
rm -rf /data/per_boot/zram_swap /data/vendor/swap 2>/dev/null
sysctl -w vm.swappiness=0 2>/dev/null
sysctl -w vm.dirty_background_ratio=5 2>/dev/null
sysctl -w vm.dirty_ratio=10 2>/dev/null
sysctl -w vm.vfs_cache_pressure=100 2>/dev/null

# 5. Trim duplicate apps in headless User 0 (User 10 stays intact)
pm enable --user 0 com.android.vending >/dev/null 2>&1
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
    com.google.android.marvin.talkback \
    com.google.android.googlequicksearchbox \
    com.android.chrome; do
    am force-stop --user 0 "$pkg" 2>/dev/null
    pm disable-user --user 0 "$pkg" 2>/dev/null
done

for pkg in \
    com.google.android.retaildemo \
    com.google.android.federatedcompute \
    com.google.android.ondevicepersonalization.services \
    com.google.android.snapshotservice \
    com.android.simappdialog \
    com.android.emergency \
    com.android.eyedropper; do
    am force-stop "$pkg" 2>/dev/null
    pm disable-user --user 10 "$pkg" 2>/dev/null
done

# 6. Desktop multitasking tuning
setprop persist.sys.max_cached_processes 64
setprop ro.sys.fw.bg_apps_limit 64
setprop sys.use_fifo_ui 1
sync
