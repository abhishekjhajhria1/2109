import { forwardRef, useRef, type AnchorHTMLAttributes, type PointerEvent } from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

// Drawn the way a student draws a button in the margin: a marker outline and
// a solid shadow offset to one side - no glow, no gradient.
const buttonVariants = cva(
  "group relative inline-flex min-h-11 items-center justify-center gap-2 whitespace-nowrap rounded-md border-2 border-foreground font-semibold transition-[background-color,box-shadow,color] duration-200 ease-out will-change-transform active:shadow-none",
  {
    variants: {
      variant: {
        hero: "bg-primary text-primary-foreground shadow-[3px_3px_0_0_hsl(var(--foreground))] hover:bg-[hsl(228_62%_42%)]",
        ghost: "bg-surface text-foreground shadow-[3px_3px_0_0_hsl(var(--foreground)/0.3)] hover:bg-surface-2",
        link: "border-0 px-0 text-primary-bright underline decoration-2 underline-offset-4 hover:decoration-primary-bright",
      },
      size: {
        sm: "px-4 py-2 text-sm",
        md: "px-5 py-2.5 text-[0.95rem]",
        lg: "px-7 py-3.5 text-base",
      },
    },
    defaultVariants: { variant: "hero", size: "md" },
  },
);

export interface ButtonProps extends AnchorHTMLAttributes<HTMLAnchorElement>, VariantProps<typeof buttonVariants> {
  arrow?: boolean;
}

/**
 * Every button on the site goes somewhere, so every button is a link. With a
 * mouse, a button leans a few pixels towards the pointer and springs back when
 * it leaves; a press sinks it, on touch too.
 */
export const Button = forwardRef<HTMLAnchorElement, ButtonProps>(
  ({ className, variant, size, arrow, children, onPointerMove, onPointerLeave, ...props }, ref) => {
    const own = useRef<HTMLAnchorElement | null>(null);
    const lean = (e: PointerEvent<HTMLAnchorElement>) => {
      onPointerMove?.(e);
      const el = own.current;
      if (!el || e.pointerType !== "mouse" || variant === "link") return;
      const r = el.getBoundingClientRect();
      const x = ((e.clientX - r.left) / r.width - 0.5) * 8;
      const y = ((e.clientY - r.top) / r.height - 0.5) * 6;
      el.style.transition = "transform 0.18s cubic-bezier(0.22,1,0.36,1)";
      el.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px)`;
    };
    const settle = (e: PointerEvent<HTMLAnchorElement>) => {
      onPointerLeave?.(e);
      const el = own.current;
      if (!el) return;
      el.style.transition = "transform 0.6s cubic-bezier(0.34,1.56,0.64,1)";
      el.style.transform = "";
    };
    return (
      <a
        ref={(el) => {
          own.current = el;
          if (typeof ref === "function") ref(el);
          else if (ref) ref.current = el;
        }}
        className={cn(buttonVariants({ variant, size }), className)}
        onPointerMove={lean}
        onPointerLeave={settle}
        {...props}
      >
        {children}
        {arrow && (
          <span aria-hidden="true" className="transition-transform duration-300 ease-out group-hover:translate-x-1">
            &rarr;
          </span>
        )}
      </a>
    );
  },
);
Button.displayName = "Button";
