#include <QByteArray>
#include <QMap>
#include <QSettings>
#include <QString>
#include <QtEndian>
#include <cstdio>

struct Pairing {
    QString name;
    int target;
    quint32 keyType;
    QByteArray registration;
    QByteArray remotePlay;
    QString address;
    bool operator==(const Pairing &) const = default;
};

struct Snapshot {
    QByteArray account;
    QMap<QByteArray, Pairing> consoles;
    bool valid;
};

static Snapshot readPairings(QSettings &ini)
{
    const auto value = ini.value("settings/psn_account_id").toString();
    bool decimal = false;
    auto number = qToLittleEndian(value.toULongLong(&decimal));
    auto account = decimal ? QByteArray(reinterpret_cast<const char *>(&number), sizeof(number))
                           : QByteArray::fromBase64(value.toLatin1());
    Snapshot result{account, {}, account.size() == 8};
    QMap<QByteArray, QString> addresses;
    const auto manualCount = ini.beginReadArray("manual_hosts");
    for (int index = 0; index < manualCount; ++index) {
        ini.setArrayIndex(index);
        const auto mac = ini.value("registered_mac").toByteArray();
        if (ini.value("registered").toBool() && !addresses.contains(mac))
            addresses.insert(mac, ini.value("host").toString());
    }
    ini.endArray();
    const auto count = ini.beginReadArray("registered_hosts");
    for (int index = 0; index < count; ++index) {
        ini.setArrayIndex(index);
        const auto mac = ini.value("server_mac").toByteArray();
        Pairing entry{ini.value("server_nickname").toString(), ini.value("target").toInt(),
                      ini.value("rp_key_type").toUInt(), ini.value("rp_regist_key").toByteArray(),
                      ini.value("rp_key").toByteArray(), addresses.value(mac)};
        result.valid &= mac.size() == 6 && entry.registration.size() == 16 && entry.remotePlay.size() == 16
                        && !result.consoles.contains(mac) && ini.contains("rp_key_type") && ini.contains("target");
        result.consoles.insert(mac, entry);
    }
    ini.endArray();
    result.valid &= count > 0 && ini.status() == QSettings::NoError;
    return result;
}

int main(int argc, char *argv[])
{
    if (argc != 3) {
        std::fprintf(stderr, "Usage: compare-pairings DESKTOP.ini IPAD.ini\n");
        return 2;
    }
    QSettings original(QString::fromUtf8(argv[1]), QSettings::IniFormat);
    QSettings exported(QString::fromUtf8(argv[2]), QSettings::IniFormat);
    const auto before = readPairings(original);
    const auto after = readPairings(exported);
    const bool equal = before.valid && after.valid && before.account == after.account && before.consoles == after.consoles;
    const bool separate = exported.value("settings/this_profile").toString() == "chiaki-ng-iPad";
    std::printf("desktop=%lld iPad=%lld pairing_fields_match=%s separate_profile=%s\n",
                static_cast<long long>(before.consoles.size()), static_cast<long long>(after.consoles.size()),
                equal ? "yes" : "no", separate ? "yes" : "no");
    return equal && separate ? 0 : 1;
}
