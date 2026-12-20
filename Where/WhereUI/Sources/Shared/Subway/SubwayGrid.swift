import CoreGraphics

/// The name sets the tile size for the full card. Align the first rows to
/// the title so a taller estimate cannot shift the lettering or its joints.
nonisolated struct SubwayGrid {
    let inscription: SubwayInscription?
    let pitch: CGFloat
    let origin: CGPoint
    let columns: Int
    let rows: Int
    let titleRows: CGFloat

    init(size: CGSize, letterPitch: CGFloat, inscription: SubwayInscription?) {
        self.inscription = inscription
        let fitted = inscription.map { size.width / $0.tabletWidth } ?? letterPitch
        pitch = fitted > 0 ? min(letterPitch, fitted) : letterPitch
        let titleHeight = inscription?.titleHeight(at: letterPitch) ?? size.height
        titleRows = ceil(titleHeight / pitch)
        columns = Int(ceil(size.width / pitch))
        origin = CGPoint(
            x: (size.width - CGFloat(columns) * pitch) / 2,
            y: (titleHeight - titleRows * pitch) / 2,
        )
        rows = Int(ceil((size.height - origin.y) / pitch))
    }

    /// Snap both edges to full courses so a strip of tiles follows the
    /// existing joints, even on cards with unusually long names.
    func aligned(_ rect: CGRect) -> CGRect {
        let x = ((rect.minX - origin.x) / pitch).rounded()
        let y = ((rect.minY - origin.y) / pitch).rounded()
        return CGRect(
            x: origin.x + x * pitch,
            y: origin.y + y * pitch,
            width: (rect.width / pitch).rounded() * pitch,
            height: max(1, (rect.height / pitch).rounded()) * pitch,
        )
    }
}
