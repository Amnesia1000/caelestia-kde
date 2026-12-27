#pragma once

#include <KConfig>
#include <KSharedConfig>

namespace caelestia::port {

inline bool syncConfig(const KSharedConfig::Ptr& config) {
#if KCONFIG_VERSION_MAJOR > 6 || (KCONFIG_VERSION_MAJOR == 6 && KCONFIG_VERSION_MINOR >= 33)
    return config->syncNow();
#else
    return config->sync();
#endif
}

} // namespace caelestia::port
