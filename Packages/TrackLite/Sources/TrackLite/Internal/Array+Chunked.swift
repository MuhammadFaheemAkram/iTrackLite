//
//  Array+Chunked.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

extension Array {
    /// Splits the array into consecutive chunks of at most `size` elements.
    ///
    /// Used by the upload pipeline to turn the pending queue into batches, e.g.
    /// 100 events with `size == 20` become five batches of 20.
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return isEmpty ? [] : [self] }
        return stride(from: 0, to: count, by: size).map { start in
            Array(self[start..<Swift.min(start + size, count)])
        }
    }
}
