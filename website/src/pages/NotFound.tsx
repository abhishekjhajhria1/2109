import { Page } from "@/components/site/Page";
import { Button } from "@/components/ui/button";
import { BoxDrawing } from "@/components/site/Drawings";

/**
 * The page a wrong address lands on: its still from the film, the label, the
 * headline and one line at the bottom left, and the one way back - an ivory
 * button under the line, where the home page's stills put theirs (.still .btn
 * in src/film/film.css). There is nothing more to say, so there is no body:
 * the header runs straight into the foot.
 *
 * Its own still (notfound-d/-m) is not rendered yet, so it borrows the home
 * page's scale model before the gold line is drawn - a district with nothing
 * kept in it. When notfound-d/-m land in public/assets/film-2/stills/, put
 * "notfound" back here, in `Still` and in the two preloads in 404.html.
 */
export default function NotFound() {
  return (
    <Page
      art={<BoxDrawing />}
      eyebrow="404"
      title="Nothing kept here."
      lede="This page does not exist, or it moved."
      action={<Button href="/">Back to the start</Button>}
    />
  );
}
