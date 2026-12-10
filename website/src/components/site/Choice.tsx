import { useRef, type KeyboardEvent } from "react";

/**
 * One choice among a few, as the app's own pill buttons: the chosen one ink
 * (.btn), the others quiet (.btn.line). A radiogroup: the arrow keys move
 * the choice and only the chosen pill takes Tab, so it reads and behaves as
 * one control. Used by the guide's evening and voices and For work's
 * fields since 10 Dec 2026, in place of three hand-made pickers.
 */
export function Choice<T extends string>({
  label,
  options,
  value,
  onChange,
  className,
}: {
  label: string;
  options: readonly { value: T; label: string }[];
  value: T;
  onChange: (v: T) => void;
  className?: string;
}) {
  const refs = useRef<(HTMLButtonElement | null)[]>([]);
  const at = options.findIndex((o) => o.value === value);
  const move = (e: KeyboardEvent, n: number) => {
    const step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
    const to = step === undefined ? (e.key === "Home" ? 0 : e.key === "End" ? options.length - 1 : -1) : (n + step + options.length) % options.length;
    if (to < 0) return;
    e.preventDefault();
    onChange(options[to].value);
    refs.current[to]?.focus();
  };
  return (
    <div role="radiogroup" aria-label={label} className={className ? `choice ${className}` : "choice"}>
      {options.map((o, n) => {
        const on = n === at;
        return (
          <button
            key={o.value}
            ref={(el) => {
              refs.current[n] = el;
            }}
            type="button"
            role="radio"
            aria-checked={on}
            tabIndex={on ? 0 : -1}
            className={on ? "btn" : "btn line"}
            onClick={() => onChange(o.value)}
            onKeyDown={(e) => move(e, n)}
          >
            {o.label}
          </button>
        );
      })}
    </div>
  );
}
