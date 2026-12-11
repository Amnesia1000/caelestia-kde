#pragma once

#include "../Settings/objectnode.hpp"
#include "common.hpp"

namespace caelestia::config {

class NexusConfig : public settings::ObjectNode {
    CONFIG_NODE(NexusConfig, settings::ObjectNode)

    CONFIG_PROPERTY(int, wallpapersPerRow, 4)

    // The page the window was last on, so reopening it lands where the user
    // left off instead of back at the top of the list.
    CONFIG_GLOBAL_PROPERTY(QString, lastPageKey, QString())
    CONFIG_GLOBAL_PROPERTY(int, networkRescanInterval, 15000)
    CONFIG_PROPERTY(int, maxNetworksShown, 5)
};

} // namespace caelestia::config
