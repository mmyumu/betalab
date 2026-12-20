import { useId, type SVGProps } from "react";
import { translateNow } from "@/lib/i18n";

type LabWasteBinIllustrationProps = SVGProps<SVGSVGElement> & {
  hasItems?: boolean;
  isOpen?: boolean;
  testId?: string;
};

export function LabWasteBinIllustration({
  hasItems = false, isOpen = false, testId = "lab-waste-bin-illustration", ...props
}: LabWasteBinIllustrationProps) {
  const id = useId();
  return (
    <svg aria-label={translateNow("illustration.wasteBin")} data-has-items={hasItems}
      data-open={isOpen} data-testid={testId} viewBox="0 0 120 156" {...props}>
      <defs>
        <linearGradient id={id}>
          <stop stopColor="#64869c"/><stop offset=".18" stopColor="#d1e4f2"/>
          <stop offset=".37" stopColor="#fff"/><stop offset=".8" stopColor="#c4d5e0"/>
          <stop offset="1" stopColor="#7397b4"/>
        </linearGradient>
      </defs>
      <ellipse cx="60" cy="144" rx="44" ry="8" fill="#16405a44" />
      <path d="M17 49H103L98 136C98 151 22 151 22 136Z" fill={`url(#${id})`} stroke="#567e9c"/>
      <path d="M21 130Q60 142 99 130L98 138Q60 152 22 138Z" fill="#275274"/>
      <path d="M13 44Q60 28 107 44V58Q60 73 13 58Z" fill="#115799"/>
      <ellipse cx="60" cy="45" rx="47" ry="11" fill="#0f2c46" stroke="#5293bf" strokeWidth="3" />
      <g transform={isOpen ? "translate(0 -14) scale(1 1.15)" : undefined}>
        <rect x="12" y="37" width="96" height="11" rx="5" fill="#0f63b5"/>
        <ellipse cx="60" cy="37" rx="48" ry={isOpen ? 18 : 10} fill="#388cdf" stroke="#92cdff" />
        <path d="M40 38L44 30H76L80 38" stroke="#124f91" strokeWidth="5" fill="none"/>
      </g>
      <path d="M60 75L83 113H37Z" stroke="#243842" fill="#ffcf51" strokeLinejoin="round" strokeWidth="3" />
      <path d="M60 88V100M60 104V108" stroke="#243842" strokeWidth="5" />
      <rect x="87" y="75" width="4" height="43" rx="2" fill="#91abbd"/>
      {hasItems && <rect x="87" y="96" width="4" height="22" rx="2" fill="#e08423"/>}
    </svg>
  );
}
