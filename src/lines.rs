//! 內建台詞：日文一行，下面一行是介面語言的翻譯（日文介面就只有日文）。
//! 使用者沒改過的內建台詞，換語言時會跟著換；改過的不動。

use crate::config::Profile;
use crate::i18n::Lang;

/// 日文原句（{漢字|かな} 是注音）
pub const JA: [&str; 10] = [
    "オラ、わくわくしてきたぞ！",
    "いまから{本気|ほんき}{出|だ}すぞ！",
    "やったー！",
    "さすがだな！",
    "おっす！オラ{悟空|ごくう}！",
    "もっと{強|つよ}いやつと{戦|たたか}いてえ！",
    "むにゃむにゃ…",
    "どうする？",
    "{腹|はら}へったなあ…",
    "そろそろ{寝|ね}たほうがいいぞ",
];

/// 翻譯，每列的順序跟 Lang 一樣；日文那格空著
const TR: [[&str; 10]; 21] = [
    // zh
    [
        "我開始興奮起來了！",
        "現在要拿出真本事了！",
        "成功啦！",
        "真有你的！",
        "嘿！我是悟空！",
        "好想跟更強的傢伙打一場！",
        "呼嚕呼嚕…",
        "換你決定囉！",
        "肚子餓了啊…",
        "差不多該去睡了喔",
    ],
    // ja
    ["", "", "", "", "", "", "", "", "", ""],
    // en
    [
        "I'm getting excited!",
        "Time to get serious!",
        "We did it!",
        "Nice work!",
        "Hey! I'm Goku!",
        "I want to fight someone even stronger!",
        "Zzz…",
        "Your call!",
        "I'm so hungry…",
        "You should get some sleep soon.",
    ],
    // ko
    [
        "가슴이 두근거리기 시작했어!",
        "이제부터 진심으로 간다!",
        "해냈다!",
        "역시 대단한걸!",
        "안녕! 나는 손오공!",
        "더 강한 녀석이랑 싸우고 싶어!",
        "쿨쿨…",
        "이제 네가 정해!",
        "배고프다…",
        "슬슬 자는 게 좋겠어",
    ],
    // cn
    [
        "我开始兴奋起来了！",
        "现在要拿出真本事了！",
        "成功啦！",
        "真有你的！",
        "嘿！我是悟空！",
        "好想跟更强的家伙打一场！",
        "呼噜呼噜…",
        "换你决定咯！",
        "肚子饿了啊…",
        "差不多该去睡了哦",
    ],
    // es
    [
        "¡Esto me emociona!",
        "¡Ahora voy en serio!",
        "¡Lo logramos!",
        "¡Bien hecho!",
        "¡Hola! ¡Soy Goku!",
        "¡Quiero pelear con alguien aún más fuerte!",
        "Zzz…",
        "¡Tú decides!",
        "Qué hambre tengo…",
        "Ya deberías irte a dormir.",
    ],
    // ar
    [
        "بدأت أتحمس!",
        "الآن سأقاتل بجدية!",
        "لقد نجحنا!",
        "أحسنت!",
        "مرحبًا! أنا غوكو!",
        "أريد أن أقاتل شخصًا أقوى!",
        "زززز…",
        "القرار لك!",
        "أنا جائع جدًا…",
        "حان وقت النوم تقريبًا.",
    ],
    // th
    [
        "ตื่นเต้นขึ้นมาแล้วสิ!",
        "ทีนี้เอาจริงแล้วนะ!",
        "สำเร็จแล้ว!",
        "เก่งมาก!",
        "หวัดดี! ข้าคือโกคู!",
        "อยากสู้กับคนที่แข็งแกร่งกว่านี้!",
        "คร่อก…",
        "แล้วแต่นายเลย!",
        "หิวจังเลย…",
        "ได้เวลาไปนอนแล้วนะ",
    ],
    // vi
    [
        "Hào hứng quá đi!",
        "Giờ mình nghiêm túc đây!",
        "Thành công rồi!",
        "Giỏi lắm!",
        "Chào! Mình là Goku!",
        "Muốn đấu với người mạnh hơn nữa!",
        "Khò khò…",
        "Bạn quyết đi!",
        "Đói bụng quá…",
        "Nên đi ngủ thôi.",
    ],
    // id
    [
        "Aku jadi bersemangat!",
        "Sekarang aku serius!",
        "Berhasil!",
        "Hebat!",
        "Hai! Aku Goku!",
        "Aku ingin melawan yang lebih kuat!",
        "Zzz…",
        "Kamu yang putuskan!",
        "Laparnya…",
        "Sudah waktunya tidur.",
    ],
    // ms
    [
        "Saya rasa teruja!",
        "Sekarang saya serius!",
        "Berjaya!",
        "Hebatnya!",
        "Hai! Saya Goku!",
        "Saya mahu lawan orang yang lebih kuat!",
        "Zzz…",
        "Awak yang tentukan!",
        "Laparnya…",
        "Dah tiba masa untuk tidur.",
    ],
    // fil
    [
        "Nasasabik na ako!",
        "Seseryosohin ko na ito!",
        "Nagawa natin!",
        "Ang galing mo!",
        "Hoy! Ako si Goku!",
        "Gusto kong lumaban sa mas malakas pa!",
        "Zzz…",
        "Ikaw ang bahala!",
        "Gutom na ako…",
        "Matulog ka na maya-maya.",
    ],
    // km
    [
        "ខ្ញុំចាប់ផ្ដើមរំភើបហើយ!",
        "ពេលនេះខ្ញុំធ្វើពិតប្រាកដហើយ!",
        "ជោគជ័យហើយ!",
        "ពូកែមែន!",
        "សួស្ដី! ខ្ញុំគឺហ្គោគូ!",
        "ចង់ប្រយុទ្ធជាមួយអ្នកខ្លាំងជាងនេះ!",
        "Zzz…",
        "អ្នកសម្រេចចិត្តចុះ!",
        "ឃ្លានណាស់…",
        "ដល់ពេលគេងហើយ",
    ],
    // my
    [
        "စိတ်လှုပ်ရှားလာပြီ!",
        "အခု တကယ်လုပ်တော့မယ်!",
        "အောင်မြင်ပြီ!",
        "တော်လိုက်တာ!",
        "ဟိုင်း! ငါ ဂိုကူ!",
        "ပိုသန်တဲ့သူနဲ့ တိုက်ချင်တယ်!",
        "Zzz…",
        "မင်းဆုံးဖြတ်!",
        "ဗိုက်ဆာလိုက်တာ…",
        "အိပ်သင့်ပြီနော်",
    ],
    // hi
    [
        "मुझे जोश आ रहा है!",
        "अब मैं गंभीर हूँ!",
        "कर दिखाया!",
        "बहुत बढ़िया!",
        "नमस्ते! मैं गोकू हूँ!",
        "और ताकतवर से लड़ना चाहता हूँ!",
        "Zzz…",
        "अब तुम तय करो!",
        "बहुत भूख लगी है…",
        "अब सो जाना चाहिए।",
    ],
    // fr
    [
        "Ça devient excitant !",
        "Maintenant, je passe aux choses sérieuses !",
        "On a réussi !",
        "Bien joué !",
        "Salut ! Moi, c'est Goku !",
        "Je veux affronter quelqu'un d'encore plus fort !",
        "Zzz…",
        "À toi de décider !",
        "J'ai trop faim…",
        "Tu devrais bientôt aller dormir.",
    ],
    // bn
    [
        "আমি উত্তেজিত হয়ে উঠছি!",
        "এবার আমি সিরিয়াস!",
        "পেরেছি!",
        "দারুণ!",
        "হাই! আমি গোকু!",
        "আরও শক্তিশালী কারও সাথে লড়তে চাই!",
        "Zzz…",
        "তুমিই ঠিক করো!",
        "খুব খিদে পেয়েছে…",
        "এবার ঘুমাতে যাওয়া উচিত।",
    ],
    // pt
    [
        "Estou ficando empolgado!",
        "Agora vou falar sério!",
        "Conseguimos!",
        "Mandou bem!",
        "Oi! Eu sou o Goku!",
        "Quero lutar com alguém ainda mais forte!",
        "Zzz…",
        "Você decide!",
        "Que fome…",
        "Já está na hora de dormir.",
    ],
    // ru
    [
        "Мне уже не терпится!",
        "Теперь я возьмусь всерьёз!",
        "Получилось!",
        "Молодец!",
        "Привет! Я Гоку!",
        "Хочу сразиться с кем-то ещё сильнее!",
        "Хр-р…",
        "Тебе решать!",
        "Есть хочется…",
        "Пора бы уже спать.",
    ],
    // ur
    [
        "مجھے جوش آ رہا ہے!",
        "اب میں سنجیدہ ہوں!",
        "کر دکھایا!",
        "کمال کر دیا!",
        "ہیلو! میں گوکو ہوں!",
        "مزید طاقتور سے لڑنا چاہتا ہوں!",
        "Zzz…",
        "اب تم فیصلہ کرو!",
        "بہت بھوک لگی ہے…",
        "اب سو جانا چاہیے۔",
    ],
    // de
    [
        "Jetzt wird's spannend!",
        "Jetzt mache ich ernst!",
        "Geschafft!",
        "Klasse gemacht!",
        "Hallo! Ich bin Goku!",
        "Ich will gegen jemand noch Stärkeren kämpfen!",
        "Zzz…",
        "Du entscheidest!",
        "Hab ich einen Hunger…",
        "Du solltest bald schlafen gehen.",
    ],
];

/// 第 i 句內建台詞在這個語言的樣子
pub fn text(i: usize, lang: Lang) -> String {
    text_in(i, lang as usize)
}

/// 這句是第幾句內建台詞（任何語言的版本都算）
fn which(s: &str) -> Option<usize> {
    (0..JA.len()).find(|&i| (0..TR.len()).any(|l| s == text_in(i, l)))
}

fn text_in(i: usize, l: usize) -> String {
    match TR[l][i] {
        "" => JA[i].to_string(),
        t => format!("{}\n{t}", JA[i]),
    }
}

/// 把沒改過的內建台詞換成這個語言
pub fn localize(p: &mut Profile, lang: Lang) {
    for l in p.states.iter_mut().flat_map(|s| s.lines.iter_mut()) {
        if let Some(i) = which(&l.text) {
            l.text = text(i, lang);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn follows_language() {
        let mut p = Profile::default();
        localize(&mut p, Lang::En);
        assert_eq!(p.states[1].lines[0].text, "やったー！\nWe did it!");
        localize(&mut p, Lang::Ja);
        assert_eq!(p.states[1].lines[0].text, "やったー！");
        p.states[1].lines[1].text = "自己寫的".into();
        localize(&mut p, Lang::Ko);
        assert_eq!(p.states[1].lines[0].text, "やったー！\n해냈다!");
        assert_eq!(p.states[1].lines[1].text, "自己寫的");
        localize(&mut p, Lang::Zh);
        assert_eq!(p.states[1].lines[0].text, "やったー！\n成功啦！");
    }
}
