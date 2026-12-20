import { useId } from "react";

// Only scenery. The glassware and equipment in front of it are live objects.
export function LabBackdrop() {
  const prefix = useId().replaceAll(":", "");
  const ref = (key: string) => "url(#" + prefix + key + ")";
  const bottles = [
    14, 64, 98, 184, 220, 257, 358, 403, 440, 523, 553, 588, 646, 672, 744, 792,
    850, 878, 928, 1056, 1100, 1139, 1200, 1263, 1306, 1360,
  ];
  return (
    <div aria-hidden className="lab-backdrop">
      <svg viewBox="0 0 1400 430" preserveAspectRatio="none">
        <defs>
          <linearGradient id={prefix + "steel"}>
            <stop stopColor="#0d2031" />
            <stop offset=".18" stopColor="#466677" />
            <stop offset=".28" stopColor="#1c4051" />
            <stop offset="1" stopColor="#102335" />
          </linearGradient>
          <radialGradient id={prefix + "wall"}>
            <stop stopColor="#659ba6" />
            <stop offset=".57" stopColor="#285469" />
            <stop offset="1" stopColor="#0c1e30" />
          </radialGradient>
          <linearGradient id={prefix + "flask"}>
            <stop stopColor="#9dc6d2" stopOpacity=".4" />
            <stop offset=".09" stopColor="#deffff" stopOpacity=".6" />
            <stop offset=".2" stopColor="#c1eef0" stopOpacity=".13" />
            <stop offset=".92" stopColor="#437788" stopOpacity=".2" />
            <stop offset="1" stopColor="#faffff" stopOpacity=".5" />
          </linearGradient>
          <linearGradient id={prefix + "ray"} x2="0" y2="1">
            <stop stopColor="#c1ffff" stopOpacity=".26" />
            <stop offset="1" stopColor="#a4ebff" stopOpacity="0" />
          </linearGradient>
          <filter id={prefix + "blur"}>
            <feGaussianBlur stdDeviation="3.3" />
          </filter>
          <filter
            id={prefix + "bloom"}
            x="-40%"
            y="-600%"
            width="180%"
            height="1300%"
          >
            <feGaussianBlur stdDeviation="12" />
          </filter>
        </defs>
        <rect width="1400" height="430" fill={ref("wall")} />
        <g filter={ref("blur")}>
          {[0, 262, 524, 786, 1048, 1310].map((x) => (
            <g key={x}>
              <rect
                x={x}
                y="0"
                width="247"
                height="293"
                rx="8"
                fill="#07243b"
                fillOpacity=".22"
                stroke="#88ced5"
                strokeOpacity=".2"
              />
              <rect x={x + 247} width="15" height="405" fill={ref("steel")} />
              <rect
                x={x + 177}
                y="27"
                width="43"
                height="6"
                rx="3"
                fill="#061a2b"
              />
            </g>
          ))}
          {[122, 272].map((y, row) => (
            <g key={y} transform={`translate(0 ${y})`}>
              {bottles.map((x, i) => {
                const n = i * 23 + row * 19;
                const h = 32 + (n % 51),
                  w = 16 + (n % 16);
                return (
                  <g
                    key={x}
                    transform={`translate(${x} 0)`}
                    opacity={row ? 0.92 : 0.64}
                  >
                    <path
                      d={`M0 0 V-${h - 10} Q0 -${h} ${w * 0.3} -${h} v-13 h${w * 0.4} v13 Q${w} -${h} ${w} -${h - 10} V0Z`}
                      fill={n % 4 === 0 ? "#563024" : "#0e3547"}
                    />
                    <rect
                      x="1"
                      y={-h * 0.6}
                      width={w - 2}
                      height={h * 0.6}
                      fill={["#d0894c", "#0b5b69", "#79ced5", "#091e32"][n % 4]}
                      opacity=".54"
                    />
                    <rect
                      y={-h}
                      width={w}
                      height={h}
                      rx="6"
                      fill={ref("flask")}
                    />
                    <rect
                      x={w * 0.2}
                      y={-h - 17}
                      width={w * 0.6}
                      height="11"
                      fill={n % 3 === 0 ? "#4575a3" : "#132338"}
                    />
                    <rect
                      y={-h * 0.62}
                      width={w}
                      height={h * 0.27}
                      fill="#b9d1da"
                      opacity=".56"
                    />
                  </g>
                );
              })}
              <rect width="1400" height="18" fill="#071525" />
              <rect width="1400" height="4" fill="#678090" />
            </g>
          ))}
          {[95, 370, 940, 1270].map((x) => (
            <g key={x} transform={`translate(${x},314)`}>
              <rect width="120" height="57" rx="6" fill="#1e3e52" />
              {[15, 55, 95].map((cx) => (
                <circle key={cx} cx={cx} cy="28" r="13" fill="#0d2634" />
              ))}
            </g>
          ))}
        </g>
        <path
          d="M398 0H734L410 424H74ZM784 0H842L520 424H462Z"
          fill={ref("ray")}
          opacity=".38"
        />
        {[42, 1026].map((x) => (
          <rect key={x} x={x} width="18" height="430" fill={ref("steel")} />
        ))}
        {[70, 560, 1060].map((x, i) => (
          <g key={x}>
            <rect
              x={x}
              y="136"
              width={i === 2 ? 307 : 422}
              height="9"
              fill="#83f7ff"
              filter={ref("bloom")}
            />
            <rect
              x={x}
              y="138"
              width={i === 2 ? 307 : 422}
              height="3"
              rx="2"
              fill="#b1fff7"
              opacity=".86"
            />
          </g>
        ))}
        <rect width="1400" y="403" height="27" fill="#0b1c2b" />
        <rect width="1400" y="405" height="2" fill="#8bd6e1" opacity=".6" />
      </svg>
      <div className="lab-counter" />
    </div>
  );
}
