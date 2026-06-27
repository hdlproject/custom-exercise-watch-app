import CoreMotion

protocol MotionProvider: AnyObject {
    var isDeviceMotionAvailable: Bool { get }
    func startDeviceMotionUpdates(to queue: OperationQueue, withHandler handler: @escaping CMDeviceMotionHandler)
    func stopDeviceMotionUpdates()
}

extension CMMotionManager: MotionProvider {}
