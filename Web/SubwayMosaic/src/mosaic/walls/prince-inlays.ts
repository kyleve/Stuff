import type { Polygon } from '../../rendering/geometry.ts';
import { disc, type WallContext } from './geometry.ts';

type Inlay = (shape: Polygon, color?: string) => void;

// Original studies of two pedestrians for the Prince St setting.
// The nine-inch inlays of Carrying On, by Janet Zweig with Edward
// del Rosario, are steel with stone details set into the white tile.
// https://www.janetzweig.com/public/CarryingOn.html
// https://commons.wikimedia.org/wiki/File:NYC_Subway_-_Prince_Street_Station_-_Sign_2.jpg
export function pedestrians({ bounds, crop, tile }: WallContext, course: number, line: number) {
    const width = .035 * course, height = .027 * course;
    const steel = '#514d46', slate = '#19212c', marble = '#883e2e';
    function inlay(x: number, draw: (cut: Inlay) => void) {
        if (x + 2 * course < crop.x || x - 2 * course > crop.x + crop.width) return;
        draw((shape, color = steel) => {
            const points: Polygon = shape.map(([u, v]) => [x + u * width, line + (v - 100) * height]);
            tile(points, color, .03, color === steel ? 'steel' : 'granite');
        });
    }

    // Measured against the brick courses after correcting for the
    // camera angle, the cart is eight courses left of the tablet.
    inlay(bounds.x - 8 * course, cut => {
        cut([[-28, 43], [-19, 45], [-26, 66], [-40, 93], [-36, 99], [-42, 100],
            [-49, 92], [-36, 66]]);
        cut([[-19, 42], [-11, 48], [-6, 68], [-3, 94], [4, 97], [3, 100], [-11, 100],
            [-14, 73], [-29, 50]]);
        cut([[-24, 16], [-17, 11], [-17, 7], [-14, 2], [-8, 1], [-3, 5], [-2, 11], [0, 14],
            [-4, 14], [-5, 19], [-10, 18], [-12, 26], [-14, 36], [-11, 51], [-31, 53], [-28, 30]]);
        cut([[-14, 18], [-10, 22], [-9, 34], [0, 36], [6, 39], [4, 43], [-15, 40], [-21, 24]]);
        cut([[3, 37], [37, 50], [34, 86], [16, 89], [15, 86], [31, 83], [34, 52], [2, 40]]);
        cut(disc(18, 93, 7), slate);
        cut(disc(37, 95, 5), slate);
        cut([[9, 55], [17, 48], [23, 49], [29, 44], [35, 51], [40, 67], [33, 81], [21, 87],
            [12, 80], [5, 78], [2, 64]], slate);
        cut([[29, 54], [38, 57], [47, 65], [48, 76], [42, 84], [32, 87], [35, 75]], marble);
        cut([[9, 76], [17, 72], [20, 85], [13, 84]], marble);
    });

    // A commuter walks the other way with a portfolio and shoulder bag.
    inlay(bounds.x + bounds.width + 19.4 * course, cut => {
        cut([[3, 41], [9, 45], [11, 69], [27, 94], [24, 100], [16, 99], [17, 96], [14, 89],
            [1, 72], [-6, 50]]);
        cut([[-9, 43], [0, 51], [-11, 73], [-16, 93], [-16, 100], [-31, 100], [-30, 96], [-24, 94],
            [-20, 69]]);
        cut([[-11, 5], [-8, 2], [0, 2], [5, 7], [3, 15], [8, 23], [11, 52], [-12, 52],
            [-10, 39], [-13, 27], [-8, 19], [-11, 17], [-12, 11], [-14, 10]]);
        cut([[1, 21], [6, 24], [21, 53], [18, 58], [14, 54], [-2, 32]]);
        cut([[17, 53], [19, 52], [21, 58], [28, 56], [31, 77], [16, 80], [12, 60], [19, 58]], slate);
        cut([[-18, 26], [-3, 30], [-6, 50], [-25, 45]], marble);
        cut([[-4, 20], [2, 23], [1, 39], [-4, 43], [-23, 40], [-24, 36], [-6, 36]]);
    });
}
