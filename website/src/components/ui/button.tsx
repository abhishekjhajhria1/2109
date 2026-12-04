import { forwardRef, type AnchorHTMLAttributes } from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

// The home page's buttons (.btn and .btn.line in src/film/film.css, ported to
// index.css): ivory with black words and a 2px corner for the one thing to
// do, an ivory hairline beside it for the other way, and a plain link whose
// underline is the gold. No pills, no glass.
const buttonVariants = cva("btn group", {
  variants: {
    variant: {
      hero: "",
      ghost: "line",
      light: "",
      // .btn:hover paints the ivory fill, so the link says transparent firmly.
      link: "min-h-0 rounded-none !bg-transparent px-0 font-medium text-foreground underline decoration-gold/50 decoration-1 underline-offset-[6px] hover:decoration-gold active:scale-100",
    },
    size: {
      sm: "min-h-[38px] px-[15px] text-[13.5px] font-medium",
      md: "",
      lg: "px-[26px]",
    },
  },
  defaultVariants: { variant: "hero", size: "md" },
});

export interface ButtonProps extends AnchorHTMLAttributes<HTMLAnchorElement>, VariantProps<typeof buttonVariants> {
  arrow?: boolean;
}

/** Every button on the site goes somewhere, so every button is a link. A press sinks it a little. */
export const Button = forwardRef<HTMLAnchorElement, ButtonProps>(({ className, variant, size, arrow, children, ...props }, ref) => (
  <a ref={ref} className={cn(buttonVariants({ variant, size }), className)} {...props}>
    {children}
    {arrow && (
      <span aria-hidden="true" className="transition-transform duration-300 ease-out group-hover:translate-x-1">
        &rarr;
      </span>
    )}
  </a>
));
Button.displayName = "Button";
