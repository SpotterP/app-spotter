import '../../utils/streak_pet.dart';

// Lo que ocupa la cabeza de cada mascota con sus orejas. El prototipo lo mide sobre la marcha leyendo
// píxeles; en Flutter eso no se puede hacer al pintar, así que está medido una vez y guardado aquí.
class FaceFrame {
  const FaceFrame(this.x, this.y, this.size, this.top);

  // Centro de la cara desde (50, centro de la cabeza) y lado del cuadrado que la encuadra
  final double x, y, size;
  // Lo más alto de la cabeza entera, desde su centro (negativo hacia arriba)
  final double top;
}

FaceFrame faceFrame(PetSpecies species, PetStage stage) => _frames[species]![(stage == PetStage.egg ? PetStage.baby : stage).index - 1];

// Cachorro, novato, atleta y campeón
const _frames = <PetSpecies, List<FaceFrame>>{
  PetSpecies.osi: [
    FaceFrame(0.0, -1.0, 59, -25.0),
    FaceFrame(0.0, -1.0, 55, -23.0),
    FaceFrame(0.0, -1.0, 51, -22.0),
    FaceFrame(0.0, -5.5, 54, -31.0),
  ],
  PetSpecies.zori: [
    FaceFrame(0.0, -6.5, 62, -36.0),
    FaceFrame(0.0, -6.0, 59, -34.0),
    FaceFrame(0.0, -5.5, 56, -32.0),
    FaceFrame(0.0, -5.5, 56, -32.0),
  ],
  PetSpecies.michi: [
    FaceFrame(0.0, -4.5, 58, -32.0),
    FaceFrame(0.0, -4.0, 55, -30.0),
    FaceFrame(0.0, -4.0, 53, -29.0),
    FaceFrame(0.0, -6.0, 57, -33.0),
  ],
  PetSpecies.dragon: [
    FaceFrame(0.0, -6.5, 75, -39.0),
    FaceFrame(0.0, -6.0, 67, -35.0),
    FaceFrame(0.0, -5.0, 61, -32.0),
    FaceFrame(0.0, -6.0, 59, -31.0),
  ],
  PetSpecies.panda: [
    FaceFrame(0.0, -1.5, 55, -25.0),
    FaceFrame(0.0, -1.5, 59, -26.0),
    FaceFrame(0.0, -1.5, 61, -27.0),
    FaceFrame(0.0, -7.0, 65, -38.0),
  ],
  PetSpecies.perro: [
    FaceFrame(-1.0, -4.5, 75, -33.0),
    FaceFrame(-0.5, -4.5, 70, -31.0),
    FaceFrame(-0.5, -4.0, 68, -30.0),
    FaceFrame(-0.5, -6.0, 68, -33.0),
  ],
  PetSpecies.gato: [
    FaceFrame(0.0, -5.0, 57, -32.0),
    FaceFrame(0.0, -5.0, 59, -33.0),
    FaceFrame(0.0, -5.0, 61, -33.0),
    FaceFrame(0.0, -7.0, 63, -37.0),
  ],
  PetSpecies.tigre: [
    FaceFrame(0.0, -1.0, 57, -25.0),
    FaceFrame(0.0, -1.0, 53, -23.0),
    FaceFrame(0.0, -0.5, 49, -21.0),
    FaceFrame(0.0, -5.5, 52, -30.0),
  ],
  PetSpecies.zorro: [
    FaceFrame(0.0, -9.5, 63, -39.0),
    FaceFrame(0.0, -10.5, 67, -42.0),
    FaceFrame(0.0, -10.5, 69, -43.0),
    FaceFrame(0.0, -11.0, 69, -44.0),
  ],
  PetSpecies.lobo: [
    FaceFrame(0.0, -5.0, 63, -35.0),
    FaceFrame(0.0, -4.5, 58, -32.0),
    FaceFrame(0.0, -4.5, 54, -30.0),
    FaceFrame(0.0, -5.5, 56, -30.0),
  ],
  PetSpecies.conejo: [
    FaceFrame(2.5, -11.0, 67, -43.0),
    FaceFrame(2.5, -11.5, 72, -46.0),
    FaceFrame(2.5, -12.0, 75, -48.0),
    FaceFrame(2.5, -12.5, 76, -49.0),
  ],
  PetSpecies.leon: [
    FaceFrame(0.0, 0.0, 63, -28.0),
    FaceFrame(0.0, 0.5, 65, -29.0),
    FaceFrame(0.0, 0.0, 67, -30.0),
    FaceFrame(0.0, -3.0, 69, -32.0),
  ],
  PetSpecies.elefante: [
    FaceFrame(0.0, 9.5, 101, -24.0),
    FaceFrame(0.0, 8.5, 89, -22.0),
    FaceFrame(0.0, 8.0, 81, -21.0),
    FaceFrame(0.0, -3.0, 79, -31.0),
  ],
  PetSpecies.jirafa: [
    FaceFrame(0.0, -2.0, 75, -32.0),
    FaceFrame(0.0, -1.5, 71, -30.0),
    FaceFrame(0.0, -2.0, 67, -29.0),
    FaceFrame(0.0, -5.0, 67, -29.0),
  ],
  PetSpecies.mono: [
    FaceFrame(0.0, -1.0, 65, -26.0),
    FaceFrame(0.0, -1.0, 57, -24.0),
    FaceFrame(0.0, -1.0, 53, -23.0),
    FaceFrame(0.0, -5.0, 55, -31.0),
  ],
  PetSpecies.rana: [
    FaceFrame(0.0, -1.5, 59, -25.0),
    FaceFrame(0.0, -1.5, 59, -24.0),
    FaceFrame(0.0, -1.5, 59, -23.0),
    FaceFrame(0.0, -1.5, 59, -23.0),
  ],
  PetSpecies.tortuga: [
    FaceFrame(0.0, 0.0, 55, -22.0),
    FaceFrame(0.0, 4.5, 52, -20.0),
    FaceFrame(0.0, 3.5, 48, -19.0),
    FaceFrame(0.0, -1.5, 58, -29.0),
  ],
  PetSpecies.buho: [
    FaceFrame(0.0, -4.0, 57, -30.0),
    FaceFrame(0.0, -3.5, 57, -29.0),
    FaceFrame(0.0, -3.5, 55, -28.0),
    FaceFrame(0.0, -6.5, 58, -34.0),
  ],
  PetSpecies.pinguino: [
    FaceFrame(0.0, 0.0, 55, -22.0),
    FaceFrame(0.0, 0.0, 55, -23.0),
    FaceFrame(0.0, 0.0, 57, -23.0),
    FaceFrame(0.0, -7.0, 63, -37.0),
  ],
  PetSpecies.ballena: [
    FaceFrame(0.0, -3.5, 60, -31.0),
    FaceFrame(0.0, -3.0, 65, -32.0),
    FaceFrame(0.0, -3.0, 67, -33.0),
    FaceFrame(-0.5, -4.5, 68, -35.0),
  ],
  PetSpecies.delfin: [
    FaceFrame(0.0, -5.5, 62, -35.0),
    FaceFrame(0.0, -5.0, 61, -34.0),
    FaceFrame(0.0, -5.5, 60, -34.0),
    FaceFrame(0.0, -5.5, 60, -34.0),
  ],
  PetSpecies.pulpo: [
    FaceFrame(0.0, -1.0, 55, -24.0),
    FaceFrame(0.0, -1.0, 55, -25.0),
    FaceFrame(0.0, -1.0, 55, -26.0),
    FaceFrame(0.0, -6.5, 64, -37.0),
  ],
  PetSpecies.abeja: [
    FaceFrame(0.0, -4.5, 60, -33.0),
    FaceFrame(-0.5, -4.5, 60, -33.0),
    FaceFrame(0.0, -4.5, 61, -33.0),
    FaceFrame(0.0, -7.0, 65, -36.0),
  ],
  PetSpecies.mariposa: [
    FaceFrame(0.0, -4.5, 60, -33.0),
    FaceFrame(0.0, -5.0, 59, -33.0),
    FaceFrame(0.0, -4.5, 58, -32.0),
    FaceFrame(0.0, -6.5, 62, -34.0),
  ],
  PetSpecies.dinosaurio: [
    FaceFrame(0.0, -3.0, 57, -30.0),
    FaceFrame(0.0, -3.0, 57, -30.0),
    FaceFrame(0.0, -3.0, 57, -30.0),
    FaceFrame(0.0, -5.0, 61, -34.0),
  ],
  PetSpecies.unicornio: [
    FaceFrame(0.0, -6.5, 73, -38.0),
    FaceFrame(0.0, -6.5, 77, -39.0),
    FaceFrame(0.0, -6.5, 79, -39.0),
    FaceFrame(0.0, -6.5, 79, -40.0),
  ],
  PetSpecies.koala: [
    FaceFrame(0.0, 0.0, 81, -25.0),
    FaceFrame(0.0, 0.0, 79, -25.0),
    FaceFrame(0.5, 0.0, 78, -25.0),
    FaceFrame(0.5, -7.5, 78, -35.0),
  ],
  PetSpecies.hipopotamo: [
    FaceFrame(0.0, -0.5, 57, -25.0),
    FaceFrame(0.0, -0.5, 53, -24.0),
    FaceFrame(0.0, -0.5, 51, -23.0),
    FaceFrame(0.0, -5.0, 57, -32.0),
  ],
  PetSpecies.canguro: [
    FaceFrame(0.0, -5.0, 71, -39.0),
    FaceFrame(0.0, -4.5, 62, -34.0),
    FaceFrame(0.0, -4.0, 57, -31.0),
    FaceFrame(0.0, -4.0, 55, -30.0),
  ],
  PetSpecies.erizo: [
    FaceFrame(0.0, -5.5, 71, -35.0),
    FaceFrame(0.0, -5.5, 69, -34.0),
    FaceFrame(0.0, -5.5, 67, -34.0),
    FaceFrame(0.0, -6.5, 67, -33.0),
  ],
  PetSpecies.mapache: [
    FaceFrame(0.0, -1.5, 61, -26.0),
    FaceFrame(0.0, -1.0, 57, -24.0),
    FaceFrame(0.0, -1.0, 55, -23.0),
    FaceFrame(0.0, -5.5, 56, -32.0),
  ],
};
