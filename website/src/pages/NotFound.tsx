import { Page } from "@/components/site/Page";
import { Button } from "@/components/ui/button";

/**
 * The page a wrong address lands on, in Plates (dec-site-plates, 10 Dec
 * 2026): the head in type - the label, the headline and one line - over the
 * day's band, and the one way back, an ink pill under the line. There is
 * nothing more to say, so there is no body: the header runs straight into
 * the foot.
 */
export default function NotFound() {
  return (
    <Page
      eyebrow="404"
      title="Nothing kept here."
      lede="This page does not exist, or it moved."
      action={<Button href="/">Back to the start</Button>}
    />
  );
}
