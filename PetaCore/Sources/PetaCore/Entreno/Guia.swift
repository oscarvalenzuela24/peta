import Foundation

public struct Guia: Sendable {
    public let musculos: [String]
    public let consejos: [String]

    public static func de(_ ejercicioId: String) -> Guia? {
        todas[ejercicioId]
    }

    private init(_ musculos: [String], _ consejos: String...) {
        self.musculos = musculos
        self.consejos = consejos
    }

    static let todas: [String: Guia] = [
        "goblet": Guia(["Cuádriceps", "Glúteo", "Core"], "Mancuerna pegada al pecho y codos hacia abajo.", "Baja entre los talones, con las rodillas siguiendo las puntas.", "Sube empujando el suelo con todo el pie."),
        "bulgara": Guia(["Cuádriceps", "Glúteo"], "El pie de atrás apoyado por el empeine en el banco.", "Baja en vertical hasta que la rodilla de atrás casi toque el suelo.", "Haz las mismas repeticiones con cada pierna."),
        "sentadilla-trx": Guia(["Cuádriceps", "Glúteo"], "Brazos estirados y correas tensas.", "Siéntate atrás sin tirar con los brazos.", "Sube apretando los glúteos."),
        "sentadilla": Guia(["Cuádriceps", "Glúteo"], "Pies a la anchura de los hombros.", "Cadera atrás y abajo, espalda larga.", "Brazos al frente para equilibrarte."),
        "zancada-mancuernas": Guia(["Glúteo", "Cuádriceps"], "Paso largo y tronco recto.", "La rodilla de atrás baja hacia el suelo.", "Empuja con el talón delantero."),
        "zancada": Guia(["Glúteo", "Cuádriceps"], "Paso largo y tronco recto.", "La rodilla de atrás baja hacia el suelo.", "Alterna las piernas."),
        "rdl": Guia(["Isquiotibiales", "Glúteo", "Espalda baja"], "Rodillas apenas flexionadas.", "Lleva la cadera atrás con las mancuernas rozando las piernas.", "Para antes de que se redondee la espalda."),
        "peso-muerto": Guia(["Isquiotibiales", "Glúteo", "Espalda"], "Barra sobre el medio del pie y pegada a las piernas.", "Pecho arriba y espalda neutra antes de tirar.", "Extiende cadera y rodillas a la vez."),
        "hip-thrust": Guia(["Glúteo"], "Escápulas en el borde del banco y barra en la cadera.", "Mentón recogido al subir.", "Aprieta un segundo arriba."),
        "puente": Guia(["Glúteo", "Isquiotibiales"], "Talones cerca de los glúteos.", "Sube hasta alinear rodillas, cadera y hombros.", "Aprieta arriba sin arquear la espalda."),
        "press-mancuernas": Guia(["Pecho", "Tríceps", "Hombro"], "Escápulas juntas y pies firmes.", "Baja hasta la altura del pecho con los codos a 45°.", "Empuja sin chocar las mancuernas."),
        "press-suelo": Guia(["Pecho", "Tríceps"], "Tumbado con las rodillas flexionadas.", "Baja hasta que los brazos toquen el suelo.", "Pausa corta y empuja. El suelo te protege: no hay rack."),
        "press-inclinado": Guia(["Pecho superior", "Hombro", "Tríceps"], "Banco a unos 30°.", "Baja controlando hasta el pecho alto.", "Empuja hacia arriba y un poco atrás."),
        "fondos": Guia(["Pecho", "Tríceps"], "Hombros abajo, lejos de las orejas.", "Baja hasta que el codo llegue a 90°.", "Inclínate un poco para cargar el pecho."),
        "flexiones": Guia(["Pecho", "Tríceps", "Core"], "Cuerpo en línea recta de cabeza a talones.", "Manos algo más abiertas que los hombros.", "Si cuesta, apoya las rodillas."),
        "flexiones-inclinadas": Guia(["Pecho", "Tríceps", "Core"], "Manos en el borde del banco.", "Cuerpo en línea recta.", "Cuanto más bajo el apoyo, más cuesta."),
        "militar": Guia(["Hombro", "Tríceps", "Core"], "Barra a la altura de las clavículas.", "Aprieta glúteos y abdomen.", "Sube en línea recta y mete la cabeza al pasar."),
        "press-hombro": Guia(["Hombro", "Tríceps"], "Mancuernas junto a las orejas.", "No arquees la zona lumbar.", "Sube hasta casi estirar los codos."),
        "pica": Guia(["Hombro", "Tríceps"], "Cadera alta formando una V.", "Lleva la coronilla hacia delante de las manos.", "Empuja el suelo para volver."),
        "remo-barra": Guia(["Espalda", "Bíceps"], "Tronco inclinado y espalda neutra.", "Tira hacia el ombligo con los codos cerca.", "No te ayudes con un tirón de cadera."),
        "remo-mancuerna": Guia(["Espalda", "Bíceps"], "Mano y rodilla apoyadas en el banco.", "Lleva el codo hacia la cadera.", "Baja hasta estirar del todo."),
        "remo-trx": Guia(["Espalda", "Bíceps", "Core"], "Cuerpo recto como una tabla.", "Junta las escápulas al tirar.", "Cuanto más horizontal, más difícil."),
        "superman": Guia(["Espalda baja", "Glúteo"], "Boca abajo con los brazos al frente.", "Levanta pecho y piernas a la vez.", "Mira al suelo y aguanta un segundo."),
        "dominadas": Guia(["Dorsal", "Bíceps"], "Empieza colgado con los hombros activos.", "Lleva los codos hacia las costillas.", "Si no salen, haz solo la bajada despacio."),
        "dominadas-negativas": Guia(["Dorsal", "Bíceps"], "Sube de un salto hasta la barbilla sobre la barra.", "Baja en 4 o 5 segundos.", "Cada bajada cuenta como una repetición."),
        "curl-martillo": Guia(["Bíceps", "Antebrazo"], "Palmas mirándose.", "Codos pegados al cuerpo.", "Sube sin balancearte."),
        "curl-barra": Guia(["Bíceps"], "Agarre a la anchura de los hombros.", "Codos quietos a los lados.", "Baja en 2 o 3 segundos."),
        "curl-trx": Guia(["Bíceps"], "Inclínate hacia atrás con las palmas arriba.", "Lleva las manos a la frente sin bajar los codos.", "Más horizontal, más difícil."),
        "triceps-frances": Guia(["Tríceps"], "Una mancuerna con las dos manos, sobre la cabeza.", "Baja por detrás doblando solo los codos.", "Estira arriba sin arquear la espalda."),
        "patada-triceps": Guia(["Tríceps"], "Tronco inclinado y codo pegado al costado.", "Estira el brazo hacia atrás.", "Solo se mueve el antebrazo."),
        "fondos-banco": Guia(["Tríceps", "Hombro"], "Manos en el borde del banco, a tu espalda.", "Baja hasta que el codo llegue a 90°.", "Piernas estiradas para más dificultad."),
        "flexiones-diamante": Guia(["Tríceps", "Pecho"], "Manos juntas bajo el pecho.", "Codos cerca del cuerpo.", "Apoya las rodillas si cuesta."),
        "elevacion-lateral": Guia(["Hombro"], "Codos apenas doblados.", "Sube hasta la altura del hombro.", "Poco peso y sin impulso."),
        "gemelos": Guia(["Gemelos"], "Sube sobre la punta de los pies.", "Aguanta un segundo arriba.", "Baja despacio, mejor desde un escalón."),
        "gemelos-mancuernas": Guia(["Gemelos"], "Una mancuerna en cada mano.", "Sube sobre las puntas y aguanta.", "Baja despacio."),
        "caminata": Guia(["Corazón", "Piernas"], "Ritmo al que puedes hablar pero no cantar.", "Espalda recta y brazos sueltos.", "Fuera de casa o en el sitio."),
        "face-pull-trx": Guia(["Hombro posterior", "Trapecio"], "Codos altos.", "Tira hacia la frente abriendo las manos.", "Cuerpo firme e inclinado."),
        "curl": Guia(["Bíceps"], "Codos pegados al cuerpo.", "Sube sin balancearte.", "Baja en dos o tres segundos."),
        "y-tumbado": Guia(["Trapecio", "Hombro posterior"], "Boca abajo con los brazos en Y.", "Pulgares hacia arriba.", "Sube poco y despacio."),
        "rodillas": Guia(["Abdomen", "Flexores de cadera"], "Antebrazos apoyados y espalda en el respaldo.", "Sube las rodillas enrollando la pelvis.", "Baja sin balancearte."),
        "crunch": Guia(["Abdomen"], "Zona lumbar apoyada en la curva del banco.", "Sube costillas hacia la cadera.", "No tires del cuello."),
        "plancha": Guia(["Core"], "Codos bajo los hombros.", "Aprieta abdomen y glúteos.", "Respira sin dejar caer la cadera."),
        "eliptica": Guia(["Cardio", "Piernas"], "Postura alta, sin colgarte de los brazos.", "Ritmo en el que puedas hablar con frases cortas."),
        "caminadora": Guia(["Cardio", "Piernas"], "Empieza suave cinco minutos.", "Pisa bajo el cuerpo, con pasos cortos."),
        "jumping-jacks": Guia(["Cardio", "Todo el cuerpo"], "Aterriza suave sobre las puntas.", "Mantén un ritmo constante."),
    ]
}
