import type { ComponentPropsWithoutRef } from "react";

type NativeImageProps = ComponentPropsWithoutRef<"img">;

export function NativeImage({ alt, decoding = "async", loading = "lazy", ...props }: NativeImageProps) {
  // Blob-Previews und dynamische PocketBase-URLs laufen hier bewusst nativ statt über next/image.
  // eslint-disable-next-line @next/next/no-img-element
  return <img alt={alt} decoding={decoding} loading={loading} {...props} />;
}