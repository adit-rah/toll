import Pages
import Promises
import Proof

/// The one check of every page is `Proof`'s. These are its names for a feature's tests.
public typealias Robot<F: Feature> = Proof.Robot<F>
public typealias Moments = Proof.Moments
