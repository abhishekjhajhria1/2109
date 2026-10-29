import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

/** Where the beta is asked for: an email with the two things we need to know. */
export const BETA_MAIL =
  "mailto:hello@saekhi.com?subject=Saekhi%20beta&body=I%20am%20studying%3A%0AMy%20phone%3A%0A";
