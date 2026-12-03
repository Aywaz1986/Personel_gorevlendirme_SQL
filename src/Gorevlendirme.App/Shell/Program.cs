namespace Gorevlendirme;

static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        if (YetkiDusurucu.Dene(args)) return;   // yönetici olarak açıldıysa normal yetkiyle yeniden başlatıldı (Dilim 50)
        if (YerelCalistirici.Dene(args)) return;   // ağ klasöründen açıldıysa yerel kopya başlatıldı (Dilim 46)
        ApplicationConfiguration.Initialize();
        Application.Run(new MainForm());
    }
}
