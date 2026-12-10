import { forwardRef, type AnchorHTMLAttributes } from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

// The site's buttons (.btn and .btn.line in index.css, the Pastel planner): an
// ink pill with paper words for the one thing to do, a white sticker beside it
// for the other way, and a plain link with a thick soft underline. No glass.
const buttonVariants = cva("btn group", {
  variants: {
    variant: {
      hero: "",
      ghost: "line",
      light: "",
      // .btn paints an ink pill, so the link says transparent and borderless firmly.
      link: "min-h-0 rounded-none border-0 !bg-transparent px-0 font-semibold text-foreground underline decoration-foreground/35 decoration-2 underline-offset-[6px] hover:decoration-foreground active:scale-100",
    },
    size: {
      sm: "min-h-[40px] px-4 text-[14.5px]",
      md: "",
      lg: "px-[26px]",
    },
  },
  defaultVariants: { variant: "hero", size: "md" },
});

export interface ButtonProps extends AnchorHTMLAttributes<HTMLAnchorElement>, VariantProps<typeof buttonVariants> {
  arrow?: boolean;
}

/** Every button on the site goes somewhere, so every button is a link. A press sinks it into the page. */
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
