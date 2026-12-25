/** Reads no further than a request can honestly be, whatever it says its length is. */
export async function upTo(request: Request, most: number): Promise<string | null> {
  const reader = request.body?.getReader();
  if (!reader) return "";
  const decoder = new TextDecoder();
  let body = "";
  let length = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return body + decoder.decode();
    length += value.byteLength;
    if (length > most) {
      await reader.cancel();
      return null;
    }
    body += decoder.decode(value, { stream: true });
  }
}
