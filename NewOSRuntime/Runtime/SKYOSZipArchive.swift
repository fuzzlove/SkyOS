import Foundation

enum SKYOSZipArchive {
    struct Entry: Equatable {
        var path: String
        var contents: Data

        init(path: String, contents: String) {
            self.path = path
            self.contents = Data(contents.utf8)
        }

        init(path: String, contents: Data) {
            self.path = path
            self.contents = contents
        }
    }

    static func makeArchive(entries: [Entry]) -> Data {
        var archive = Data()
        var centralDirectory = Data()
        var offset: UInt32 = 0
        let timestamp = dosTimestamp(Date())

        for entry in entries where entry.path.isEmpty == false {
            let name = entry.path.replacingOccurrences(of: "\\", with: "/")
            let nameData = Data(name.utf8)
            let crc = crc32(entry.contents)
            let size = UInt32(entry.contents.count)

            var local = Data()
            local.appendLE(UInt32(0x04034b50))
            local.appendLE(UInt16(20))
            local.appendLE(UInt16(0))
            local.appendLE(UInt16(0))
            local.appendLE(timestamp.time)
            local.appendLE(timestamp.date)
            local.appendLE(crc)
            local.appendLE(size)
            local.appendLE(size)
            local.appendLE(UInt16(nameData.count))
            local.appendLE(UInt16(0))
            local.append(nameData)
            local.append(entry.contents)
            archive.append(local)

            var central = Data()
            central.appendLE(UInt32(0x02014b50))
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(timestamp.time)
            central.appendLE(timestamp.date)
            central.appendLE(crc)
            central.appendLE(size)
            central.appendLE(size)
            central.appendLE(UInt16(nameData.count))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt32(0))
            central.appendLE(offset)
            central.append(nameData)
            centralDirectory.append(central)

            offset += UInt32(local.count)
        }

        let centralOffset = UInt32(archive.count)
        archive.append(centralDirectory)
        var end = Data()
        end.appendLE(UInt32(0x06054b50))
        end.appendLE(UInt16(0))
        end.appendLE(UInt16(0))
        end.appendLE(UInt16(entries.count))
        end.appendLE(UInt16(entries.count))
        end.appendLE(UInt32(centralDirectory.count))
        end.appendLE(centralOffset)
        end.appendLE(UInt16(0))
        archive.append(end)
        return archive
    }

    static func writeArchive(named fileName: String, entries: [Entry]) throws -> URL {
        let safeName = SkyOSDataManager.safeName(fileName).replacingOccurrences(of: ".zip", with: "") + ".zip"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SKYOS-Exports", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(safeName)
        try makeArchive(entries: entries).write(to: url, options: .atomic)
        return url
    }

    private static func dosTimestamp(_ date: Date) -> (date: UInt16, time: UInt16) {
        let components = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max((components.year ?? 1980) - 1980, 0)
        let month = components.month ?? 1
        let day = components.day ?? 1
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        let second = (components.second ?? 0) / 2
        return (
            UInt16((year << 9) | (month << 5) | day),
            UInt16((hour << 11) | (minute << 5) | second)
        )
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffffffff
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                let mask = UInt32(bitPattern: Int32(-(Int(crc & 1))))
                crc = (crc >> 1) ^ (0xedb88320 & mask)
            }
        }
        return ~crc
    }
}

private extension Data {
    mutating func appendLE(_ value: UInt16) {
        append(UInt8(value & 0xff))
        append(UInt8((value >> 8) & 0xff))
    }

    mutating func appendLE(_ value: UInt32) {
        append(UInt8(value & 0xff))
        append(UInt8((value >> 8) & 0xff))
        append(UInt8((value >> 16) & 0xff))
        append(UInt8((value >> 24) & 0xff))
    }
}
