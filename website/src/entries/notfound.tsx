// The shared sheet first, so a page's own CSS (imported by the page) comes after it and wins ties.
import "../index.css";
import NotFound from "@/pages/NotFound";
import { boot } from "./boot";

boot(NotFound);
