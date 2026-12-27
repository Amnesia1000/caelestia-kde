#include "keyboardport.hpp"

#include <qregularexpression.h>

namespace caelestia::port {

KeyboardPort::KeyboardPort(std::unique_ptr<KeyboardBackend> backend, QObject* parent)
    : QObject(parent)
    , m_backend(std::move(backend)) {
    connect(m_backend.get(), &KeyboardBackend::layoutsChanged, this, [this] {
        Q_EMIT layoutsChanged();
        Q_EMIT activeLayoutChanged();
    });
    connect(m_backend.get(), &KeyboardBackend::activeIndexChanged, this, [this] {
        Q_EMIT activeIndexChanged();
        Q_EMIT activeLayoutChanged();
    });
    connect(m_backend.get(), &KeyboardBackend::capsLockChanged, this, &KeyboardPort::capsLockChanged);
    connect(m_backend.get(), &KeyboardBackend::numLockChanged, this, &KeyboardPort::numLockChanged);
    connect(m_backend.get(), &KeyboardBackend::startedChanged, this, &KeyboardPort::startedChanged);
}

KeyboardPort::~KeyboardPort() = default;

QVariantList KeyboardPort::layouts() const {
    return m_backend->layouts();
}

int KeyboardPort::activeIndex() const {
    return m_backend->activeIndex();
}

QString KeyboardPort::activeLabel() const {
    const QVariantList items = m_backend->layouts();
    const int index = m_backend->activeIndex();
    if (index < 0 || index >= items.size())
        return {};
    return items.at(index).toMap().value(QStringLiteral("label")).toString();
}

QString KeyboardPort::activeShortLabel() const {
    const QVariantList items = m_backend->layouts();
    const int index = m_backend->activeIndex();
    if (index < 0 || index >= items.size())
        return {};
    const QVariantMap item = items.at(index).toMap();
    return shortLabel(item.value(QStringLiteral("label")).toString(), item.value(QStringLiteral("token")).toString());
}

bool KeyboardPort::capsLock() const {
    return m_backend->capsLock();
}

bool KeyboardPort::numLock() const {
    return m_backend->numLock();
}

bool KeyboardPort::started() const {
    return m_backend->started();
}

void KeyboardPort::start() {
    m_backend->start();
}

void KeyboardPort::refresh() {
    m_backend->refresh();
}

void KeyboardPort::switchTo(int index) {
    m_backend->switchTo(index);
}

// NOLINTNEXTLINE(readability-convert-member-functions-to-static): QML invokable on the port instance
QString KeyboardPort::shortLabel(const QString& label, const QString& token) const {
    static const QRegularExpression s_alphaToken(
        QStringLiteral("^[a-z]{2,3}$"), QRegularExpression::CaseInsensitiveOption);
    const QString normalizedToken = token.trimmed();
    if (s_alphaToken.match(normalizedToken).hasMatch())
        return normalizedToken.toLower();

    QString source = label.isEmpty() ? normalizedToken : label;
    source.remove(QRegularExpression(QStringLiteral("\\s*\\([^)]*\\)")));
    source.remove(QRegularExpression(QStringLiteral("[^a-z]"), QRegularExpression::CaseInsensitiveOption));
    return source.left(3).toLower();
}

} // namespace caelestia::port
