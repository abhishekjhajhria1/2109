// The shared sheet first, so a page's own CSS (imported by the page) comes after it and wins ties.
import "../index.css";
import Investors from "@/pages/Investors";
import { boot } from "./boot";

boot(Investors);
