namespace Gorevlendirme;

static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        if (YerelCalistirici.Dene(args)) return;   // ağ klasöründen açıldıysa yerel kopya başlatıldı (Dilim 46)
        ApplicationConfiguration.Initialize();
        Application.Run(new MainForm());
    }
}
