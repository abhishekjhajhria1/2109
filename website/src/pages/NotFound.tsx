import { Page } from "@/components/site/Page";
import { Button } from "@/components/ui/button";

/**
 * The page a wrong address lands on: its still from the film, the label, the
 * headline and one line at the bottom left, and the one way back - an ivory
 * button under the line, where the home page's stills put theirs (.still .btn
 * in src/film/film.css). There is nothing more to say, so there is no body:
 * the header runs straight into the foot.
 */
export default function NotFound() {
  return (
    <Page
      still="notfound"
      eyebrow="404"
      title="Nothing kept here."
      lede="This page does not exist, or it moved."
      action={<Button href="/">Back to the start</Button>}
    />
  );
}
