#include "compositorport.hpp"

namespace caelestia::port {

CompositorPort::CompositorPort(std::unique_ptr<CompositorBackend> backend, QObject* parent)
    : QObject(parent)
    , m_backend(std::move(backend)) {
    connect(m_backend.get(), &CompositorBackend::loadedEffectsChanged, this, &CompositorPort::loadedEffectsChanged);
    connect(m_backend.get(), &CompositorBackend::scriptFinished, this, &CompositorPort::scriptFinished);
}

CompositorPort::~CompositorPort() = default;

QString CompositorPort::desktopName() const {
    return m_backend->desktopName();
}

bool CompositorPort::isKde() const {
    return m_backend->isKde();
}

QVariantList CompositorPort::loadedEffects() const {
    QVariantList effects;
    for (const QString& name : m_backend->loadedEffects())
        effects.append(name);
    return effects;
}

bool CompositorPort::betterBlurDxEnabled() const {
    return m_backend->betterBlurDxEnabled();
}

void CompositorPort::refreshEffects() {
    m_backend->refreshEffects();
}

bool CompositorPort::setEffectLoaded(const QString& name, bool loaded) {
    return m_backend->setEffectLoaded(name, loaded);
}

bool CompositorPort::reconfigure() {
    return m_backend->reconfigure();
}

bool CompositorPort::setMagicLampEnabled(bool enabled) {
    const bool ok = m_backend->setMagicLampEnabled(enabled);
    Q_EMIT settingsChanged();
    return ok;
}

bool CompositorPort::setTabBoxHighlightWindows(bool enabled) {
    const bool ok = m_backend->setTabBoxHighlightWindows(enabled);
    Q_EMIT settingsChanged();
    return ok;
}

bool CompositorPort::setTabBoxCurrentDesktopOnly(bool enabled) {
    const bool ok = m_backend->setTabBoxCurrentDesktopOnly(enabled);
    Q_EMIT settingsChanged();
    return ok;
}

bool CompositorPort::setTabBoxAllScreens(bool enabled) {
    const bool ok = m_backend->setTabBoxAllScreens(enabled);
    Q_EMIT settingsChanged();
    return ok;
}

bool CompositorPort::setTabBoxShowMinimized(bool enabled) {
    const bool ok = m_backend->setTabBoxShowMinimized(enabled);
    Q_EMIT settingsChanged();
    return ok;
}

bool CompositorPort::runScript(const QString& path, const QString& body) {
    return m_backend->runScript(path, body);
}

} // namespace caelestia::port
