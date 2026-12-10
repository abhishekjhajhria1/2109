// The shared sheet first, so a page's own CSS (imported by the page) comes after it and wins ties.
import "../index.css";
import Work from "@/pages/Work";
import { boot } from "./boot";

boot(Work);
