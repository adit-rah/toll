// Everything that loads this module sees the lock as if it were still part of it, until the screens
// from before the parts are gone. A new part imports `Lock` itself.
@_exported import Lock
