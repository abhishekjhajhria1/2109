import { forwardRef, useRef, type AnchorHTMLAttributes, type PointerEvent } from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

// Pills, as sarvam.ai draws them (1 Nov 2026): a dark one for the thing to
// do, a pane of glass beside it for the other way, and a plain link.
const buttonVariants = cva(
  "group relative inline-flex min-h-11 items-center justify-center gap-2 whitespace-nowrap rounded-full font-medium transition-[background-color,box-shadow,color,transform] duration-200 ease-out will-change-transform active:scale-[0.98]",
  {
    variants: {
      variant: {
        hero: "bg-navy text-white shadow-[inset_0_1px_0_rgb(255_255_255/0.16),0_10px_24px_-12px_hsl(var(--navy)/0.7)] hover:bg-[hsl(233_32%_22%)]",
        ghost: "liquid text-foreground hover:bg-white/80",
        light: "bg-white text-navy shadow-[0_10px_24px_-12px_rgb(0_0_0/0.6)] hover:bg-white/90",
        link: "min-h-0 rounded-none px-0 text-indigo underline decoration-1 underline-offset-[6px] hover:decoration-2 active:scale-100",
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
      const x = ((e.clientX - r.left) / r.width - 0.5) * 6;
      const y = ((e.clientY - r.top) / r.height - 0.5) * 4;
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
