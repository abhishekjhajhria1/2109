import { SkyShell, PageHead } from "@/components/sky/Sky";

/** Any path that is not a file. */
export default function NotFound() {
  return (
    <SkyShell>
      <PageHead kicker="404" title="Nothing kept here.">
        <p>This page does not exist, or it moved.</p>
        <div className="acts"><a className="btn" href="/">Back to the start</a></div>
      </PageHead>
    </SkyShell>
  );
}
