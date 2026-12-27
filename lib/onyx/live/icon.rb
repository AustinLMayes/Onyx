# Draws a page number 6 on a lit button as a Windows .ico, sized for everything from the taskbar to the desktop
module Onyx::Live::Icon
    extend self

    SIZES = [16, 24, 32, 48, 64, 128, 256]
    INK = [20, 20, 24]
    STROKE = 0.14
    BOWL = [0.5, 0.63, 0.165]
    STEM = [0.725, 0.63, 0.39]
    STEM_TOP = 1.2

    def build(color)
        images = SIZES.map { |size| image(size, color) }
        offset = 6 + 16 * SIZES.size
        entries = SIZES.zip(images).map do |size, data|
            [size % 256, size % 256, 0, 0, 1, 32, data.bytesize, offset].pack("C4v2V2").tap { offset += data.bytesize }
        end
        [[0, 1, SIZES.size].pack("v3"), *entries, *images].join
    end

    private

    # Icon bitmaps are bottom-up BGRA and claim twice their height, for the 1-bit mask that follows the pixels
    def image(size, color)
        pixels = (0...size).to_a.reverse.flat_map { |y| (0...size).flat_map { |x| pixel(x, y, size, color) } }
        mask = "\0".b * ((size + 31) / 32 * 4 * size)
        [40, size, size * 2, 1, 32, 0, pixels.size + mask.bytesize, 0, 0, 0, 0].pack("V3v2V6") + pixels.pack("C*") + mask
    end

    def pixel(x, y, size, color)
        u, v = [x, y].map { |n| (n + 0.5) / size }
        ink = coverage(six(u, v), size)
        rgb = color.zip(INK).map { |lit, dark| (lit + (dark - lit) * ink).round }
        [*rgb.reverse, (coverage(button(u, v), size) * 255).round]
    end

    def coverage(distance, size)
        (0.5 - distance * size).clamp(0, 1)
    end

    def button(u, v, half = 0.48, radius = 0.16)
        dx, dy = [u, v].map { |n| (n - 0.5).abs - half + radius }
        Math.hypot([dx, 0].max, [dy, 0].max) + [[dx, dy].max, 0].min - radius
    end

    def six(u, v)
        [ring(u, v, *BOWL), stem(u, v, *STEM)].min - STROKE / 2
    end

    def ring(u, v, cx, cy, radius)
        (Math.hypot(u - cx, v - cy) - radius).abs
    end

    def stem(u, v, cx, cy, radius)
        return ring(u, v, cx, cy, radius) if Math.atan2(cy - v, cx - u).between?(0, STEM_TOP)
        Math.hypot(u - cx + radius * Math.cos(STEM_TOP), v - cy + radius * Math.sin(STEM_TOP))
    end
end
