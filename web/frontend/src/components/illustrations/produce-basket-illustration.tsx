import { useId, type SVGProps } from "react";

type ProduceBasketIllustrationProps = SVGProps<SVGSVGElement> & {
  itemCount?: number;
  testId?: string;
};

export function ProduceBasketIllustration({
  itemCount = 0,
  testId = "produce-basket-illustration",
  ...props
}: ProduceBasketIllustrationProps) {
  const id = useId();
  return (
    <svg data-item-count={itemCount} data-testid={testId} viewBox="0 0 320 220" {...props}>
      <defs>
        <linearGradient id={id + "case"}>
          <stop stopColor="#638aa6" /><stop offset=".09" stopColor="#d9e8f3" />
          <stop offset=".3" stopColor="#fff" /><stop offset=".88" stopColor="#c1d3e2" />
          <stop offset="1" stopColor="#557b99" />
        </linearGradient>
        <linearGradient id={id + "rim"} x2="0" y2="1">
          <stop stopColor="#469def" /><stop offset="1" stopColor="#094891" />
        </linearGradient>
      </defs>
      <ellipse cx="160" cy="197" rx="131" ry="12" fill="#133b6140" />
      <path d="M22 84L45 44H275L298 84V106H22Z" fill="#557793" stroke="#2372b4" strokeWidth="9" strokeLinejoin="round"/>
      <path d="M35 85L53 64H265L286 85" fill="#98b5ca" />
      {Array.from({ length: Math.min(itemCount, 5) }, (_, i) =>
        <g key={i} transform={`translate(${63 + i * 36} ${24 + 6 * (i % 2)}) rotate(${i % 2 ? 6 : -6})`}>
          <path d="M0 0H82L85 100H-4Z" fill="#edf8ff" fillOpacity=".87" stroke="#7497b1" strokeWidth="2"/>
          <path d="M1 7H81M1 12H81" stroke="#219bb6" strokeWidth="3" />
          <circle cx="40" cy="59" r="27" fill="#b34737" />
          <path d="M40 36Q39 18 58 22Q55 34 40 36" fill="#589651" />
          <rect x="14" y="46" width="56" height="25" fill="white" />
          <path d="M19 58H64" stroke="#203c51" strokeWidth="13" strokeDasharray="2 2 4 2 1 3" />
        </g>)}
      <path d="M24 96H296L284 182Q282 196 269 196H51Q38 196 36 182Z" fill={`url(#${id}case)`} stroke="#7392aa" strokeWidth="2"/>
      <rect x="14" y="80" width="292" height="25" rx="7" fill={`url(#${id}rim)`} stroke="#145598" />
      <path d="M21 84H298" stroke="#bce5ff" strokeWidth="3" />
      <rect x="110" y="112" width="100" height="18" rx="9" fill="#385a71" stroke="#fff" strokeWidth="3" />
      <path d="M52 111L59 183M66 111L72 183M268 111L261 183M254 111L248 183" stroke="#809fb8" strokeWidth="5"/>
      <rect x="99" y="140" width="122" height="39" rx="4" fill="white" stroke="#8da8be" />
      <path d="M112 159H208" stroke="#23415d" strokeWidth="21" strokeDasharray="2 3 6 3 1 4 3 2" />
    </svg>
  );
}
