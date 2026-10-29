import { forwardRef, type AnchorHTMLAttributes } from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

const buttonVariants = cva(
  "group inline-flex min-h-11 items-center justify-center gap-2 whitespace-nowrap rounded-full font-semibold transition-all duration-300 ease-out active:scale-[0.98]",
  {
    variants: {
      variant: {
        hero: "bg-primary text-primary-foreground shadow-glow hover:-translate-y-0.5 hover:bg-[hsl(228_62%_54%)]",
        ghost: "border bg-surface/60 text-foreground hover:border-primary-bright/50 hover:bg-surface-2",
        link: "px-0 text-primary-bright underline-offset-4 hover:underline",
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

/** Every button on the site goes somewhere, so every button is a link. */
export const Button = forwardRef<HTMLAnchorElement, ButtonProps>(
  ({ className, variant, size, arrow, children, ...props }, ref) => (
    <a ref={ref} className={cn(buttonVariants({ variant, size }), className)} {...props}>
      {children}
      {arrow && (
        <span aria-hidden="true" className="transition-transform duration-300 group-hover:translate-x-1">
          &rarr;
        </span>
      )}
    </a>
  ),
);
Button.displayName = "Button";
