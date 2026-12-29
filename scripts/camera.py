# SPDX-License-Identifier: GPL-2.0-or-later
"""Adapt the private Kernarium camera backend to Oniro's packed UVC format."""
from pathlib import Path
p = Path('.deps/Kernarium-OH/darwin/device/camera/camera_device.cpp')
s = p.read_text()
if 'packYuyv(' in s:
    raise SystemExit
s = s.replace('return pitchOf(stream) * (stream.height + stream.height / 2);', 'return stream.width * 2 * stream.height;')
s = s.replace('{videoPlaneSize(stream), pitchOf(stream)}', '{videoPlaneSize(stream), stream.width * 2}')
a = s.index('    bool writeVideo(')
b = s.index('    /* Tells', a)
v = s[a:b]
v = v[:v.index('        const bool sameSize')] + '''        if (!transformer->transform(source, crop, rotation, target)) return false;
        return packYuyv(stream, resource);
    }

'''
v = v.replace('staging.resize(size);', 'staging.resize(std::size_t(pitch) * (stream.height + stream.height / 2));')
v = v.replace('return transferSegments(mapper, regions.get(), resource.planes[0], staging, true);', 'return packYuyv(stream, resource);')
s = s[:a]+'''    std::vector<std::uint8_t> packedVideo;
    bool packYuyv(const Stream& stream, const Resource& resource)
    {
        if ((stream.width | stream.height) & 1u) return false;
        packedVideo.resize(videoPlaneSize(stream));
        const std::size_t pitch = pitchOf(stream);
        for (unsigned row = 0; row < stream.height; ++row) {
            const auto* y = staging.data() + pitch * row;
            const auto* uv = staging.data() + pitch * (stream.height + row / 2);
            auto* dst = packedVideo.data() + std::size_t(row) * stream.width * 2;
            for (unsigned x = 0; x < stream.width; ++x) {
                dst[2*x] = y[x];
                dst[2*x+1] = uv[x];
            }
        }
        return transferSegments(mapper, regions.get(), resource.planes[0], packedVideo, true);
    }

'''+v+s[b:]
a = s.index('    /* Writes a black picture')
b = s.index('    void arm(', a)
s = s[:a]+'''    [[nodiscard]] bool writeBlack(const Stream& stream, const Resource& resource)
    {
        packedVideo.resize(videoPlaneSize(stream));
        for (std::size_t i = 0; i < packedVideo.size(); i += 2) {
            packedVideo[i] = 0;
            packedVideo[i+1] = 128;
        }
        return transferSegments(mapper, regions.get(), resource.planes[0], packedVideo, true);
    }

'''+s[b:]
assert 'return stream.width * 2 * stream.height;' in s and 'videoPlaneSize(stream), stream.width * 2' in s
s = s.replace("constexpr std::size_t blackChunkBytes = 64 * 1024;", "")
p.write_text(s)
