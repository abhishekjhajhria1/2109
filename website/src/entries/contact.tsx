// The shared sheet first, so a page's own CSS (imported by the page) comes after it and wins ties.
import "../index.css";
import Contact from "@/pages/Contact";
import { boot } from "./boot";

boot(Contact);
