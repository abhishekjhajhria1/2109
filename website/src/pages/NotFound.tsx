import { Page } from "@/components/site/Page";
import { Button } from "@/components/ui/button";

export default function NotFound() {
  return (
    <Page still="notfound" eyebrow="404" title="Nothing kept here." lede="This page does not exist, or it moved.">
      <section className="pb-32">
        <div className="container text-center">
          <Button href="/" size="lg" arrow>
            Back to the start
          </Button>
        </div>
      </section>
    </Page>
  );
}
